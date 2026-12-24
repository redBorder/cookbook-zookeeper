class Zookeeper
  # Data dir of the zookeeper that runs now
  module Datadir
    # dataDir of the zoo.cfg written by a previous run, nil if there is none
    def current_zookeeper_datadir(zoocfg = '/etc/zookeeper/zoo.cfg')
      return unless ::File.exist?(zoocfg)

      datadir = ::File.read(zoocfg)[/^\s*dataDir\s*=\s*(\S+)/, 1]
      datadir&.chomp('/')
    end
  end
end
