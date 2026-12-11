# Cookbook:: zookeeper
# Provider:: config

action :add do
  begin
    cbk_name = new_resource.cbk_name
    memory = new_resource.memory
    logdir = new_resource.logdir
    datadir = new_resource.datadir
    user = new_resource.user
    group = new_resource.group
    port = new_resource.port
    hosts = new_resource.hosts
    memory = new_resource.memory
    classpath = new_resource.classpath
    log4j = new_resource.log4j
    jvmflags = new_resource.jvmflags
    zoomain = new_resource.zoomain
    zoocfg = new_resource.zoocfg

    dnf_package 'zookeeper' do
      action :upgrade
    end

    execute 'create_user' do
      command "/usr/sbin/useradd -r #{user}"
      ignore_failure true
      not_if "getent passwd #{user}"
    end

    service 'zookeeper' do
      service_name 'zookeeper'
      ignore_failure true
      supports status: true, reload: true, restart: true, enable: true
      action [:enable, :start]
    end

    directory logdir do
      owner user
      group group
      mode '0770'
      action :create
    end

    directory '/etc/zookeeper' do
      owner 'zookeeper'
      group 'zookeeper'
      mode '0770'
      action :create
    end

    directory datadir do
      owner 'zookeeper'
      group 'zookeeper'
      mode '0700'
      recursive true
      action :create
    end

    # zookeeper server ids: stable, reserved once per node (see libraries/myid.rb)
    myid_file = "#{datadir}/myid"
    current_id = ::File.exist?(myid_file) ? ::File.read(myid_file).strip.to_i : nil
    legacy = hosts.each_with_index.map { |h, i| [h, i + 1] }.to_h
    myids = Zookeeper::Myid.new(new_resource.knife_config)
    if myids.available?
      ids = myids.reservations
      if hosts.include?(node.name)
        own = myids.reserve(node.name, current_id, ids)
        if own
          ids[node.name] = own
        else
          Chef::Log.error("zookeeper: could not reserve a myid for #{node.name}")
        end
      end
      # A host without a reservation yet (its first chef-client run is pending, or the cluster is
      # being migrated) keeps its position in the list while no other node has reserved that id.
      servers = hosts.map { |h| [h, ids[h] || (ids.values.include?(legacy[h]) ? nil : legacy[h])] }.select { |_, id| id }
    else
      # e.g. the proxy, a standalone zookeeper without knife admin access
      Chef::Log.warn("zookeeper: #{new_resource.knife_config} not found, myid is the position in the hosts list") if hosts.size > 1
      servers = legacy.to_a
    end
    zk_index = hosts.include?(node.name) ? (servers.to_h[node.name] || 254) : 254
    if current_id && current_id != 254 && current_id != zk_index
      Chef::Log.warn("zookeeper: myid of #{node.name} changes from #{current_id} to #{zk_index}")
    end

    template '/etc/zookeeper/zoo.cfg' do
      source 'zoo.cfg.erb'
      owner 'root'
      group 'root'
      mode '0644'
      cookbook cbk_name
      notifies :restart, 'service[zookeeper]'
      variables(servers: servers, data_dir: datadir, port: port)
    end

    template '/etc/zookeeper/logback.xml' do
      source 'zookeeper_logback.xml.erb'
      owner 'root'
      group 'root'
      mode '0644'
      cookbook cbk_name
      variables(logdir: logdir)
      notifies :restart, 'service[zookeeper]'
    end

    template '/etc/sysconfig/zookeeper' do
      source 'zookeeper_sysconfig.erb'
      owner 'root'
      group 'root'
      mode '0644'
      cookbook cbk_name
      variables(memory: memory, classpath: classpath, zoomain: zoomain, log4j: log4j, jvmflags: jvmflags, zoocfg: zoocfg)
      notifies :restart, 'service[zookeeper]'
    end

    template "#{datadir}/myid" do
      source 'zookeeper_myid.erb'
      owner user
      group group
      mode '0644'
      cookbook cbk_name
      retries 2
      variables(zk_index: zk_index)
      notifies :restart, 'service[zookeeper]'
      # notifies :run, "execute[force_chef_client_wakeup]", :delayed
    end

    template '/etc/zookeeper.list' do
      source 'hosts.list.erb'
      owner 'root'
      group 'root'
      mode '0644'
      cookbook cbk_name
      variables(hosts: hosts)
      # notifies :restart, "service[nmspd]", :delayed if manager_services["nmspd"]
      # notifies :restart, "service[nprobe]", :delayed if manager_services["nprobe"]
    end

    template '/etc/logrotate.d/zookeeper' do
      source 'zookeeper_log-rotate.erb'
      owner 'root'
      group 'root'
      mode '0644'
      retries 2
      cookbook cbk_name
      variables(logdir: logdir)
    end

    Chef::Log.info('Zookeeper cookbook has been processed')
  rescue => e
    Chef::Log.error(e.message)
  end
end

action :remove do
  begin
    service 'zookeeper' do
      service_name 'zookeeper'
      supports status: true, stop: true
      action [:disable, :stop]
    end

    # dir_list = %w(datadir logdir /etc/zookeeper)

    # file_list = %w(/etc/zookeeper/zoo.cfg /etc/zookeeper/log4j.properties /etc/sysconfig/zookeeper #{datadir}/myid /etc/zookeeper.list)

    # dir_list.each do |dir|
    #   directory dir do
    #     recursive true
    #     action :delete
    #   end
    # end

    # file_list.each do |file_tmp|
    #   file file_tmp do
    #     action :delete
    #   end
    # end

    # removing package
    # dnf_package 'zookeeper' do
    #   action :remove
    # end

    Chef::Log.info('Zookeeper cookbook has been processed')
  rescue => e
    Chef::Log.error(e.message)
  end
end

action :register do
  ipaddress = new_resource.ipaddress

  begin
    unless node['zookeeper']['registered']
      query = {}
      query['ID'] = "zookeeper-#{node['hostname']}"
      query['Name'] = 'zookeeper'
      query['Address'] = ipaddress
      query['Port'] = 2181
      json_query = Chef::JSONCompat.to_json(query)

      execute 'Register service in consul' do
        command "curl -X PUT http://localhost:8500/v1/agent/service/register -d '#{json_query}' &>/dev/null"
        action :nothing
      end.run_action(:run)

      node.normal['zookeeper']['registered'] = true
    end

    Chef::Log.info('Zookeeper service has been registered to consul')
  rescue => e
    Chef::Log.error(e.message)
  end
end

action :deregister do
  begin
    if node['zookeeper']['registered']
      execute 'Deregister service in consul' do
        command "curl -X PUT http://localhost:8500/v1/agent/service/deregister/zookeeper-#{node['hostname']} &>/dev/null"
        action :nothing
      end.run_action(:run)

      node.normal['zookeeper']['registered'] = false
    end

    Chef::Log.info('Zookeeper has been deregistered to consul')
  rescue => e
    Chef::Log.error(e.message)
  end
end
