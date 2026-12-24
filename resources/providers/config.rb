# Cookbook:: zookeeper
# Provider:: config

include Zookeeper::Servers
include Zookeeper::Datadir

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
    # The unit only passes JVMFLAGS to java (MEMTOTAL is not used): with no jvmflags the JVM
    # took 25% of the RAM as heap, over the MemoryHigh of zookeeper. The heap is 3/4 of the
    # memory of zookeeper (room for the non heap memory), and an OOM makes zookeeper exit
    # so systemd starts it again
    jvmflags = "-Xms#{memory * 3 / 4}k -Xmx#{memory * 3 / 4}k -XX:+ExitOnOutOfMemoryError" if jvmflags.to_s.strip.empty?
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

    execute 'zookeeper_daemon_reload' do
      command 'systemctl daemon-reload'
      action :nothing
    end

    # The unit of the package has no Restart: a zookeeper that died stayed stopped. java
    # exits with 143 (128+SIGTERM) on a normal stop
    directory '/etc/systemd/system/zookeeper.service.d' do
      owner 'root'
      group 'root'
      mode '0755'
    end

    template '/etc/systemd/system/zookeeper.service.d/20-restart.conf' do
      source 'zookeeper_restart.conf.erb'
      owner 'root'
      group 'root'
      mode '0644'
      cookbook cbk_name
      notifies :run, 'execute[zookeeper_daemon_reload]', :immediately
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

    # Data dir zookeeper runs with now (zoo.cfg of a previous run): /tmp/zookeeper in the
    # installations before this version
    current_datadir = current_zookeeper_datadir
    migrate_datadir = !current_datadir.nil? && current_datadir != datadir && ::File.exist?("#{current_datadir}/myid")

    # Server id of each host and of this node (254: not a server)
    servers, zk_index = zookeeper_servers(hosts, server_ids)
    # With an incomplete topology, or without an id for this node, the ensemble is not changed
    keep_ensemble = (topology_degraded || zk_index.nil?) && ::File.exist?('/etc/zookeeper/zoo.cfg') && ::File.exist?("#{current_datadir || datadir}/myid")
    if keep_ensemble
      Chef::Log.warn('zookeeper: incomplete cluster topology, zoo.cfg and myid are kept')
      Chef::Log.warn("zookeeper: the data in #{current_datadir} is moved to #{datadir} in a later run") if migrate_datadir
    end
    zk_index ||= 254

    # Move the data to the new data dir before zoo.cfg points to it: zookeeper is stopped
    # so the copy is complete, and zoo.cfg restarts it with the new data dir. While zoo.cfg
    # has the old data dir (a run that failed after the copy) the copy is done again, so
    # zookeeper never starts with an old copy. The old data dir is kept.
    execute 'migrate_zookeeper_datadir' do
      command "systemctl stop zookeeper && find #{datadir} -mindepth 1 -delete && cp -a #{current_datadir}/. #{datadir}/ && (restorecon -R #{datadir} || true)"
      only_if { migrate_datadir && !keep_ensemble }
    end
    Chef::Log.info("zookeeper: moving the data from #{current_datadir} to #{datadir}") if migrate_datadir && !keep_ensemble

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

    file '/etc/systemd/system/zookeeper.service.d/20-restart.conf' do
      action :delete
      notifies :run, 'execute[zookeeper_daemon_reload_remove]', :immediately
    end

    execute 'zookeeper_daemon_reload_remove' do
      command 'systemctl daemon-reload'
      action :nothing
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
