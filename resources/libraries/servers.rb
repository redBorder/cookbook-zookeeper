class Zookeeper
  # Server ids of the ensemble (#27592).
  #
  # The id of a server used to be its position in the list of hosts, so it changed when a manager
  # joined, left or a search returned the managers incomplete. Now cookbook-rb-manager gives the
  # member id of each manager (cluster_members data bag), which never changes and is never reused.
  module Servers
    # [[host, id], ...] sorted by id, and the id of this node (254 if it is not a server, nil if it
    # is a host without an id). Without server_ids (an older cookbook-rb-manager) the id is the
    # position in hosts, as before
    def zookeeper_servers(hosts, server_ids)
      if server_ids.nil? || server_ids.empty?
        servers = hosts.each_with_index.map { |host, index| [host, index + 1] }
        return [servers, hosts.include?(node.name) ? hosts.index(node.name) + 1 : 254]
      end

      servers = hosts.map { |host| [host, server_ids[host]] }
      missing = servers.select { |_host, id| id.nil? }.map(&:first)
      Chef::Log.warn("zookeeper: no server id for #{missing.join(', ')}, left out of zoo.cfg") unless missing.empty?
      servers = servers.reject { |_host, id| id.nil? }.map { |host, id| [host, id.to_i] }.sort_by { |_host, id| id }

      own = if hosts.include?(node.name)
              server_ids[node.name] && server_ids[node.name].to_i
            else
              254
            end
      [servers, own]
    end
  end
end
