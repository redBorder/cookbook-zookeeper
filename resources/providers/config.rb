# Cookbook:: zookeeper
# Provider:: config

include Zookeeper::Servers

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
    server_ids = new_resource.server_ids.to_h
    topology_degraded = new_resource.topology_degraded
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

    # Server id of each host and of this node (254: not a server)
    servers, zk_index = zookeeper_servers(hosts, server_ids)
    # With an incomplete topology, or without an id for this node, the ensemble is not changed
    keep_ensemble = (topology_degraded || zk_index.nil?) && ::File.exist?('/etc/zookeeper/zoo.cfg') && ::File.exist?("#{datadir}/myid")
    if keep_ensemble
      Chef::Log.warn('zookeeper: incomplete cluster topology, zoo.cfg and myid are kept')
    end
    zk_index ||= 254

    template '/etc/zookeeper/zoo.cfg' do
      source 'zoo.cfg.erb'
      owner 'root'
      group 'root'
      mode '0644'
      cookbook cbk_name
      notifies :restart, 'service[zookeeper]'
      variables(servers: servers, data_dir: datadir, port: port)
      not_if { keep_ensemble }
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
      not_if { keep_ensemble }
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
