# @summary Configures named for execution on a system taking selinux into account.
#
# It pulls all config files from rsync.
#
# You will need to ensure that rsync is serving out the appropriate space so
# that the configuration can be pulled.
#
# The default SIMP configuration will do this for the 'default' space, but
# other spaces will need to be added as appropriate.
#
# @example
#   * Given 'default' configuration that you would like to serve
#   * Create a chroot pull from that domain on your DNS node
#       include 'named'
#
#   * Create the associated hieradata
#       ---
#       named::bind_dns_rsync : 'default'
#       rsync::server : 'rsync.foo.bar'
#
#   * Ensure that the rsync space is being served out properly from the rsync
#     server (probably your puppet master)
#       include 'rsync::server'
#       # The word 'default' here is the equivalent of the
#       # named::bind_dns_rsync variable above.
#       rsync::server::section { "bind_dns_default_${environment}":
#         auth_users  => ['bind_dns_default_rsync'],
#         comment     => 'DNS "default" configuration',
#         path        => "${rsync_base}/bind_dns/default",
#         hosts_allow => 127.0.0.1 # This is correct if using stunnel
#
# @param chroot_path
#   If set, enables the chroot jailed version of named.
#   Simply set to an empty string ("") if you want named outside of a chroot
#   jail with SELinux disabled.
#
#   This is the default if you do not have SELinux enabled.
#   Chroot jails for named are not compatible with SELinux and will be
#   disabled if SELinux is enforcing.
#
#   * Value in module data
#
# @param chroot
#   Toggle the use of chroot and override the autodetected setting to be
#   compatible with SELinux.
#
#   * WARNING: If you have an SELinux enabled system, forcing the chroot may
#     cause named to become non-functional.
#
# @param bind_dns_rsync
#   The target under "${rsync_base}/bind_dns" from which to fetch all
#   BIND DNS content.
#
# @param firewall
#   Enable SIMP firewall management
#
# @param rsync_server
#   The rsync server from which to pull the named configuration.
#
# @param rsync_timeout
#   The timeout when connecting to the rsync server.
#
# @param sebool_named_write_master_zones
#   The state of the `named_write_master_zones` SELinux boolean, which lets
#   named write to its working directory and zone files
#
#   * By default, the boolean is not managed and keeps the value it has on the
#     system. The EL8, EL9 and EL10 SELinux policies ship it turned on.
#   * `true` turns it on and `false` turns it off.
#   * BIND 9.16 and later (EL9 and EL10) do not start when it is off, because
#     named can't write to its working directory.
#   * Only applies when SELinux is enforcing.
#
# @param working_dir_owner
#   The owner of named's working directory (`/var/named`, or `var/named`
#   inside the chroot)
#
#   * By default, the working directory gets the ownership and permissions it
#     has on the rsync server, and Puppet doesn't change them.
#   * When this, `working_dir_group` or `working_dir_mode` is set, Puppet sets
#     it after the rsync. Set the same value on the rsync server, or each run
#     changes the directory twice and restarts named.
#
# @param working_dir_group
#   The group of named's working directory
#
#   * See `working_dir_owner`.
#
# @param working_dir_mode
#   The mode of named's working directory
#
#   * BIND 9.16 and later require it to be writable by the `named` group.
#   * See `working_dir_owner`.
#
# @author https://github.com/simp/pupmod-simp-named/graphs/contributors
#
class named (
  Stdlib::Absolutepath       $chroot_path,
  Boolean                    $chroot                          = !pick($facts['os']['selinux']['enforced'], false),
  String                     $bind_dns_rsync                  = 'default',
  Boolean                    $firewall                        = simplib::lookup('simp_options::firewall', { 'default_value' => false }),
  String                     $rsync_server                    = simplib::lookup('simp_options::rsync::server', { 'default_value' => '127.0.0.1' }),
  Variant[
    Integer[0],
    Pattern[/\A\d+\z/]
  ]                          $rsync_timeout                   = simplib::lookup('simp_options::rsync::timeout', { 'default_value' => '2' }),
  Optional[Boolean]          $sebool_named_write_master_zones = undef,
  Optional[String[1]]        $working_dir_owner               = undef,
  Optional[String[1]]        $working_dir_group               = undef,
  Optional[Stdlib::Filemode] $working_dir_mode                = undef,
) {
  if defined(Class['named::caching']) {
    fail('You cannot include both ::named and ::named::caching')
  }

  simplib::assert_metadata( $module_name )

  simplib::validate_net_list($rsync_server)

  if $chroot {
    include 'named::chroot'
    include 'named::service'
    include 'named::install'

    Class['named::install'] -> Class['named::chroot']
    Class['named::chroot'] -> Class['named::service']
  }
  else {
    include 'named::non_chroot'
    class { 'named::service': chroot => false }
    class { 'named::install': chroot => false }

    Class['named::install'] -> Class['named::non_chroot']
    Class['named::non_chroot'] -> Class['named::service']
  }

  Class['named::install'] ~> Class['named::service']

  if $sebool_named_write_master_zones =~ NotUndef and $facts['os']['selinux']['enforced'] {
    $_selboolean_value = $sebool_named_write_master_zones ? { true => 'on', default => 'off' }
    selboolean { 'named_write_master_zones':
      persistent => true,
      value      => $_selboolean_value
    }
  }

  if $firewall {
    iptables::listen::tcp_stateful { 'named_dns':
      dports       => [53],
      trusted_nets => ['ALL']
    }

    iptables::listen::udp { 'named_dns':
      dports       => [53],
      trusted_nets => ['ALL']
    }
  }
}
