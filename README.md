[![License](https://img.shields.io/:license-apache-blue.svg)](http://www.apache.org/licenses/LICENSE-2.0.html)
[![CII Best Practices](https://bestpractices.coreinfrastructure.org/projects/73/badge)](https://bestpractices.coreinfrastructure.org/projects/73)
[![Puppet Forge](https://img.shields.io/puppetforge/v/simp/named.svg)](https://forge.puppetlabs.com/simp/named)
[![Puppet Forge Downloads](https://img.shields.io/puppetforge/dt/simp/named.svg)](https://forge.puppetlabs.com/simp/named)
[![Build Status](https://travis-ci.org/simp/pupmod-simp-named.svg)](https://travis-ci.org/simp/pupmod-simp-named)

# named (BIND)


#### Table of Contents
1. [Module Description - What the module does and why it is useful](#module-description)
2. [Setup - The basics of getting started with named](#setup)
    * [What named affects](#what-named-affects)
    * [Setup requirements](#setup-requirements)
    * [Beginning with named](#beginning-with-named)
3. [Usage - Configuration options and additional functionality](#usage)
4. [Reference](#reference)
5. [Limitations - OS compatibility, etc.](#limitations)
6. [Development - Guide for contributing to the module](#development)
7. [Acceptance Tests](#acceptance-tests)


## Module Description

Installs, Configures and Manages a named service.

Options are available for caching and non-caching servers, and the choice
between placing named in chroot or non_chroot with selinux enabled.

### Caching

`simp/named` allows both the building of a non-caching named server via the
`named` class or a caching server utilizing the `named::caching` class.

### Chroot

This module will place named in a chroot at /var/named/chroot by default, but
can be overrided and selinux enforced by adding a `selinux_enforced` variable to
true in hiera or at the global variable level in the Puppet Console.

## Setup

Install `simp/named` to your modulepath. A SIMP rsync server must also be in
place to use the named module.

### What named affects

`simp/named` manages the bind packages, named services, named user/group,
named.conf, and the named directory and contents.

### Begging with named

To setup the basic named server in chroot:

```puppet
  class {'named':
    rsync_server => 'my.rsync.server',
  }
```

## Usage

### I want to use an selinux based named server not in chroot

Add the following to your Hiera File:

```
---
selinux_enforced: true
```

OR

Add selinux_enforced = true to the PE Console at the node or global level.

### I want to make a caching named server

```puppet
  class {'named::caching':
    rsync_server => 'my.rsync.server',
  }
```

### SELinux and writing to the working directory

The `named_write_master_zones` SELinux boolean lets named write to its working
directory and zone files. The EL8, EL9 and EL10 SELinux policies ship it turned
on, and BIND 9.16 and later (EL9 and EL10) do not start when it is off.

By default the `named` class doesn't manage the boolean. To set it, use
`named::sebool_named_write_master_zones`:

```yaml
---
named::sebool_named_write_master_zones: true
```

`false` turns the boolean off.

### Permissions of named's directories

BIND 9.16 and later require named's working directory (`/var/named`, or
`var/named` inside the chroot) to be writable by the `named` group, and named
writes to its `data` and `slaves` subdirectories.

With the `named` class, these directories come from the rsync server with the
ownership and permissions they have there, and by default Puppet doesn't
change them. simp-rsync-skeleton 7.1.2 and later ship them writable by named.
An rsync server installed from an earlier version keeps its `.rsync.facl`; see
the simp-rsync-skeleton CHANGELOG for the commands that update it.

If you can't update the rsync server, set `named::working_dir_owner`,
`named::working_dir_group` or `named::working_dir_mode`. Puppet then sets them
on the working directory after the rsync:

```yaml
---
named::working_dir_mode: '0770'
```

As long as the rsync server's copy differs, every run changes the directory
twice and restarts named, so update the rsync server too when you can.

With `named::caching`, set the `named::caching::working_dir_*` and
`named::caching::data_dir_*` (`owner`, `group`, `mode`) parameters to change
them. They default to what the bind packages ship.

## Breaking changes in 8.0.0

`named::sebool_named_write_master_zones` now defaults to `undef`, and the
`named` class no longer turns the `named_write_master_zones` SELinux boolean
off unless the parameter is `false`.

* A host that an earlier version already configured keeps the boolean off. On
  EL9 and EL10 named can't start in that state. Set
  `named::sebool_named_write_master_zones: true`, or run
  `setsebool -P named_write_master_zones on` once.
* To keep the boolean off on new hosts, set
  `named::sebool_named_write_master_zones: false`.

## Reference

See [REFERENCE.md](./REFERENCE.md) for the full module reference.

## Limitations

SIMP Puppet modules are generally intended to be used on a Red Hat Enterprise
Linux-compatible distribution.

## Development

Please read our [Contribution Guide](https://simp.readthedocs.io/en/stable/contributors_guide/index.html).

If you find any issues, they can be submitted to our
[JIRA](https://simp-project.atlassian.net).


## Acceptance tests

To run the system tests, you need `Vagrant` installed.

You can then run the following to execute the acceptance tests:

```shell
   bundle exec rake beaker:suites
```

Some environment variables may be useful:

```shell
   BEAKER_debug=true
   BEAKER_provision=no
   BEAKER_destroy=no
   BEAKER_use_fixtures_dir_for_modules=yes
```

*  ``BEAKER_debug``: show the commands being run on the STU and their output.
*  ``BEAKER_destroy=no``: prevent the machine destruction after the tests
   finish so you can inspect the state.
*  ``BEAKER_provision=no``: prevent the machine from being recreated.  This can
   save a lot of time while you're writing the tests.
*  ``BEAKER_use_fixtures_dir_for_modules=yes``: cause all module dependencies
   to be loaded from the ``spec/fixtures/modules`` directory, based on the
   contents of ``.fixtures.yml``. The contents of this directory are usually
   populated by ``bundle exec rake spec_prep``. This can be used to run
   acceptance tests to run on isolated networks.
