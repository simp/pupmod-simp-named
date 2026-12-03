require 'spec_helper_acceptance'

test_name 'named chroot'

describe 'named chroot' do
  let(:manifest) do
    <<~EOS
      include 'named::caching'

      named::caching::forwarders { '8.8.8.8': }
    EOS
  end

  hosts.each do |host|
    # Need this for the 'host' command
    host.install_package('bind-utils')

    context 'with internet connection' do
      it 'works with no errors' do
        apply_manifest_on(host, manifest, catch_failures: true)

        # verify chrooted service is up and running
        if pfact_on(host, 'init_systems').include?('systemd')
          on(host, 'systemctl status named-chroot') do |result|
            expect(result.stdout).to include('active (running)')
            expect(result.stdout).to match(%r{/etc/systemd/system/named-chroot.service})
          end
        else
          on(host, 'service named status')
        end
      end

      it 'is idempotent' do
        apply_manifest_on(host, manifest, catch_failures: true)
      end

      it 'makes the working and data directories writable by named' do
        # named::caching uses the chroot unless SELinux is enforcing
        chrooted = on(host, 'test -d /var/named/chroot/var/named', accept_all_exit_codes: true).exit_code.zero?
        working_dir = chrooted ? '/var/named/chroot/var/named' : '/var/named'

        on(host, "stat -c '%U:%G %a' #{working_dir} #{working_dir}/data") do |result|
          expect(result.stdout.lines.map(&:strip)).to eq(['root:named 1770', 'named:named 770'])
        end
      end

      it 'is able to lookup www.google.com from itself' do
        on(host, 'echo -e "nameserver 127.0.0.1\nsearch `facter domain`" > /etc/resolv.conf')
        on(host, 'host www.google.com')
      end
    end
  end
end
