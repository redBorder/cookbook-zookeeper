require 'chef/server_api'

class Zookeeper
  # Stable zookeeper server ids (myid).
  #
  # The id used to be the position of the node in the sorted list of managers it could see. Two
  # managers joining at the same time both took the same id, and adding, removing or renaming a
  # manager shifted the ids of the others. Now each node of an ensemble (more than one host)
  # reserves its id once, atomically, as an item of the 'zookeeper_myids' data bag
  # (item 'myid_<n>' => {'node': <node name>}): the Chef server refuses to create an item that
  # already exists (409), so two nodes never get the same id. The requests use the node's own
  # client, already authenticated in this chef-client run (managers are in the admins group).
  # Ids are never reused automatically: after removing a manager for good, free its id with
  # 'knife data bag delete zookeeper_myids myid_<n>'.
  class Myid
    BAG = 'zookeeper_myids'.freeze
    MAX_ID = 253 # 254 means "not a zookeeper server" in this cookbook

    def initialize(api = Chef::ServerAPI.new(Chef::Config[:chef_server_url]))
      @api = api
    end

    # { host => id } for the zoo.cfg of an ensemble, and the id of node_name in it (254 if none).
    # A single host (standalone zookeeper: proxy, 1 node manager) keeps id 1 and calls nothing.
    def servers(node_name, hosts)
      legacy = hosts.each_with_index.map { |h, i| [h, i + 1] }.to_h
      return [legacy.to_a, legacy[node_name] || 254] if hosts.size <= 1

      ids = reservations
      if hosts.include?(node_name)
        own = reserve(node_name, ids, legacy)
        own ? ids[node_name] = own : Chef::Log.error("zookeeper: could not reserve a myid for #{node_name}")
      end
      # A host without a reservation yet (its first chef-client run is pending, or the cluster is
      # being migrated) keeps its position in the list while no other node has reserved that id.
      list = hosts.map { |h| [h, ids[h] || (ids.values.include?(legacy[h]) ? nil : legacy[h])] }.select { |_, id| id }
      [list, list.to_h[node_name] || 254]
    end

    # { node name => id } of every reservation.
    def reservations
      items = get("data/#{BAG}") || {}
      items.keys.each_with_object({}) do |item, ids|
        id = item[/\Amyid_(\d+)\z/, 1]
        next unless id
        owner = (get("data/#{BAG}/#{item}") || {})['node']
        ids[owner] = id.to_i if owner && !ids.key?(owner)
      end
    end

    # The id of node_name: its reservation, or the lowest id that is neither reserved nor still used,
    # by position, by a host of the list without a reservation. An existing cluster keeps its ids:
    # scripts/rb_migrate_zookeeper_myid.sh reserves them on the cookbook upgrade.
    def reserve(node_name, ids, legacy)
      return ids[node_name] if ids[node_name]
      create_bag
      taken = ids.values + legacy.reject { |h, _| h == node_name || ids.key?(h) }.values
      ((1..MAX_ID).to_a - taken).each do |id|
        case create_item(id, node_name)
        when :created then return id
        when :conflict
          return id if (get("data/#{BAG}/myid_#{id}") || {})['node'] == node_name
        else return nil
        end
      end
      nil
    end

    private

    def get(path)
      @api.get(path)
    rescue Net::HTTPClientException => e
      raise unless e.response.code == '404'
      nil
    end

    def create_bag
      @api.post('data', 'name' => BAG)
    rescue Net::HTTPClientException => e
      raise unless e.response.code == '409'
    end

    def create_item(id, node_name)
      @api.post("data/#{BAG}", 'id' => "myid_#{id}", 'node' => node_name)
      :created
    rescue Net::HTTPClientException => e
      return :conflict if e.response.code == '409'
      Chef::Log.error("zookeeper: creating #{BAG}/myid_#{id}: #{e.message}")
      :error
    end
  end
end
