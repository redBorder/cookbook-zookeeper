# Cookbook:: Zookeeper
# Resource:: config

actions :add, :remove
default_action :add

attribute :cbk_name, kind_of: String, default: 'zookeeper'
attribute :logdir, kind_of: String, default: '/var/log/zookeeper'
attribute :user, kind_of: String, default: 'zookeeper'
attribute :group, kind_of: String, default: 'zookeeper'
# /tmp is cleaned by systemd-tmpfiles (files untouched for 10 days): the data of the
# installations that used /tmp/zookeeper is moved here by the :add action
attribute :datadir, kind_of: String, default: '/var/lib/zookeeper'
attribute :hosts, kind_of: Array, default: [node.name]
# { host => server id } (member ids of the cluster, cookbook-rb-manager). Empty: the position of
# the host in hosts, as before
attribute :server_ids, kind_of: Hash, default: {}
# The topology could not be read completely this run: zoo.cfg and myid are kept
attribute :topology_degraded, kind_of: [TrueClass, FalseClass, NilClass], default: false
attribute :port, kind_of: Integer, default: 2181
attribute :memory, kind_of: Integer, default: 524288
attribute :classpath, kind_of: String, default: ''
attribute :log4j, kind_of: String, default: '-Dlogback.configurationFile=/etc/zookeeper/logback.xml'
attribute :jvmflags, kind_of: String, default: ''
attribute :zoomain, kind_of: String, default: '-Dcom.sun.management.jmxremote -Dcom.sun.management.jmxremote.local.only=false org.apache.zookeeper.server.quorum.QuorumPeerMain'
attribute :zoocfg, kind_of: String, default: '/etc/zookeeper/zoo.cfg'
attribute :ipaddress, kind_of: String, default: '127.0.0.1'
