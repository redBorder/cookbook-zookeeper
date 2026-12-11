require 'json'
require 'tempfile'
require 'chef/mixin/shell_out'

class Zookeeper
  # Stable zookeeper server ids (myid).
  #
  # The id used to be the position of the node in the sorted list of managers it could see. Two
  # managers joining at the same time both took the same id, and adding, removing or renaming a
  # manager shifted the ids of the others. Now each node reserves its id once, atomically, as an
  # item of the 'zookeeper_myids' data bag (item 'myid_<n>' => {'node': <node name>}): the Chef
  # server refuses to create an item that already exists (409), so two nodes never get the same id.
  # Ids are never reused automatically: after removing a manager for good, free its id with
  # 'knife data bag delete zookeeper_myids myid_<n>'.
  class Myid
    include Chef::Mixin::ShellOut

    BAG = 'zookeeper_myids'.freeze
    MAX_ID = 253 # 254 means "not a zookeeper server" in this cookbook

    def initialize(knife_config)
      @knife_config = knife_config
    end

    # The knife admin configuration is needed to reserve ids; without it the legacy index is used.
    def available?
      ::File.exist?(@knife_config)
    end

    # { node name => id } of every reservation.
    def reservations
      out = knife_raw('GET', "/data/#{BAG}")
      return {} unless out
      JSON.parse(out).keys.each_with_object({}) do |item, ids|
        id = item[/\Amyid_(\d+)\z/, 1]
        next unless id
        data = knife_raw('GET', "/data/#{BAG}/#{item}")
        owner = data && JSON.parse(data)['node']
        ids[owner] = id.to_i if owner && !ids.key?(owner)
      end
    end

    # The id of node_name: its reservation, or a new one. The current myid file value is tried first
    # (an existing cluster keeps its ids), then the lowest free id.
    def reserve(node_name, current_id, ids)
      return ids[node_name] if ids[node_name]
      knife_raw('POST', '/data', 'name' => BAG) # 409 when the data bag already exists
      taken = ids.values
      candidates = []
      candidates << current_id if current_id && current_id.between?(1, MAX_ID) && !taken.include?(current_id)
      candidates += (1..MAX_ID).to_a - taken - candidates
      candidates.each do |id|
        return id if create_item(id, node_name)
        data = knife_raw('GET', "/data/#{BAG}/myid_#{id}")
        return id if data && JSON.parse(data)['node'] == node_name
      end
      nil
    end

    private

    def create_item(id, node_name)
      res = knife_raw('POST', "/data/#{BAG}", { 'id' => "myid_#{id}", 'node' => node_name }, true)
      res == :created
    end

    # Body of the response, nil on error. With want_status, :created or :conflict/:error.
    def knife_raw(method, path, body = nil, want_status = false)
      file = nil
      cmd = ['knife', 'raw', '-c', @knife_config, '-m', method]
      if body
        file = Tempfile.new('zk_myid')
        file.write(body.to_json)
        file.close
        cmd += ['-i', file.path]
      end
      cmd << path
      res = shell_out(*cmd, timeout: 60)
      if want_status
        return :created if res.exitstatus == 0
        return (res.stdout + res.stderr).include?('409') ? :conflict : :error
      end
      res.exitstatus == 0 ? res.stdout : nil
    ensure
      file.unlink if file
    end
  end
end
