cookbook-zookeeper CHANGELOG
===============

## 2.3.4

  - Miguel Negrón
    - [9ae3a25] Merge pull request #32 from redBorder/improvement/#28026_cookbook_sbom_deps
  - manegron
    - [d2a076e] Add the cookbook dependencies and the installed packages to the SBOM

## 2.3.3

  - Miguel Negrón
    - [da07fde] Merge pull request #31 from redBorder/improvement/#28023_actions_node24
  - manegron
    - [b4fdb2b] Update the pinned actions to their Node 24 versions

## 2.3.2

  - Miguel Negrón
    - [9d3c083] Merge pull request #27 from redBorder/improvement/#27985_pin_ci_tools
  - manegron
    - [d7ff9b5] Pin the CI tools and restrict the workflow token

## 2.3.1

  - Miguel Negrón
    - [18d9939] Merge pull request #26 from redBorder/feature/sbom
  - manegron
    - [18d9939] Generate the SBOM and the vulnerability report of each release

## 2.3.0

  - Miguel Negrón
    - [f2b387d] Merge pull request #25 from redBorder/improvement/zookeeper_restart_and_heap
  - manegron
    - [f2b387d] Merge pull request #25 from redBorder/improvement/zookeeper_restart_and_heap
    - [3b974d2] Restart zookeeper when it dies and give it a heap from its memory

## 2.2.0

  - Miguel Negrón
    - [b94588b] Merge pull request #24 from redBorder/improvement/zookeeper_datadir_var_lib
  - manegron
    - [b94588b] Merge pull request #24 from redBorder/improvement/zookeeper_datadir_var_lib
    - [f4d5f52] Move the zookeeper data out of /tmp to /var/lib/zookeeper

## 2.1.0

  - Miguel Negrón
    - [6643186] Merge pull request #23 from redBorder/improvement/#27592_cluster_members
  - manegron
    - [6643186] Merge pull request #23 from redBorder/improvement/#27592_cluster_members
    - [b8b85ce] Keep the pairs with a server id with select (cookstyle)
    - [2fd4d83] Use cluster member ids for zookeeper server ids and myid

## 2.0.0

  - Miguel Negrón
    - [8b84dde] Merge pull request #21 from redBorder/improvement/#27292_remove_consul
  - manegron
    - [8b84dde] Merge pull request #21 from redBorder/improvement/#27292_remove_consul
    - [742d9db] Fix lint
    - [66d5508] Remove consul dependencies

## 1.1.5

  - Miguel Negrón
    - [386f2a6] Merge pull request #20 from redBorder/add_info_logs
  - manegron
    - [386f2a6] Merge pull request #20 from redBorder/add_info_logs
    - [f9f4e61] Change log4j to logback.xml and logs in INFO mode

## 1.1.4

  - manegron
    - [6561b3e] Upload cookbook only if opscode-erchef is active

## 1.1.3

  - jnavarrorb
    - [2112f27] Remove executable permissions on non-executable files

## 1.1.2

  - nilsver
    - [870ad64] remove flush cache

## 1.1.1

  - Rafael Gomez
    - [ba25604] Add logrotate configuration for Zookeeper logs

## 1.1.0

  - Miguel Alvarez
    - [ebf6b79] Fix redborder rails zoo stats
    - [6ec7f0c] Specify client addr to 0.0.0.0

## 1.0.5

  - Miguel Negrón
    - [8ce8bae] Add pre and postun to clean the cookbook

## 1.0.4

  - Miguel Negrón
    - [ff8de08] Fix lint
    - [e10f142] lint providers && recipes
    - [a3fba59] lint in_hash library
    - [2cb8900] lint providers 3
    - [9fce6ec] lint providers 2
    - [7c05762] lint libraries 2
    - [9973905] lint attributes 2
    - [9d67951] Lint providers
    - [ba9e207] lint resources
    - [828dcb7] lint recipes
    - [2119e35] lint attributes
    - [88f5bd5] Update README.md
    - [5d936fb] Update rpm.yml
    - [e0dff8b] Update metadata.rb
    
## 0.0.5
- [cjmateos] - Change package resource by yum_resource

## 0.0.4
- [ejimenez] - Fixed duplicated memory attribute definition

## 0.0.3
- [ejimenez] - Changed managers by hosts

## 0.0.2
- [ejimenez] - Added "remove" option in provider

## 0.0.1
- [ejimenez] - Initial release of zookeeper

