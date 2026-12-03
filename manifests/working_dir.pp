# @summary Manages named's working directory for the `named` class
#
# The rsync copies the working directory with the ownership and permissions
# it has on the rsync server. Unless `named::working_dir_owner`,
# `named::working_dir_group` or `named::working_dir_mode` is set, this only
# makes sure the directory exists, before the rsync, so the rsync server's
# tree is the only owner of those attributes. When one is set, it's applied
# after the rsync so it overrides the server's copy.
#
# @api private
#
# @param path
#   The working directory
#
define named::working_dir (
  Stdlib::Absolutepath $path = $title,
) {
  assert_private()

  $_attributes = {
    'owner' => $named::working_dir_owner,
    'group' => $named::working_dir_group,
    'mode'  => $named::working_dir_mode,
  }.filter |$_attribute, $_value| { $_value =~ NotUndef }

  if empty($_attributes) {
    file { $path:
      ensure => 'directory',
      notify => Rsync['named'],
    }
  }
  else {
    file { $path:
      ensure  => 'directory',
      require => Rsync['named'],
      *       => $_attributes,
    }
  }
}
