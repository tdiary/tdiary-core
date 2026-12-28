require 'spec_helper'
require 'tdiary/cli'

describe TDiary::CLI, '#server' do
	let(:cgi_server) { class_double('TDiary::Server', run: nil) }
	let(:rack_server) { class_double('Rackup::Server', start: nil) }

	before do
		stub_const('TDiary::Server', cgi_server)
		stub_const('Rackup::Server', rack_server)
		stub_const('ARGV', ['server'])
	end

	def start(options)
		cli = TDiary::CLI.new([], options)
		allow(cli).to receive(:require)
		cli.server
	end

	it 'listens on the same host with --cgi' do
		start(cgi: 'cgi')
		expect(cgi_server).to have_received(:run).with(hash_including(bind: '127.0.0.1'))
	end

	it 'listens on all addresses with rack' do
		start({})
		expect(rack_server).to have_received(:start).with(hash_including(Host: '0.0.0.0'))
	end

	it 'listens on the address of --bind' do
		start(cgi: 'cgi', bind: '192.0.2.1')
		start(bind: '192.0.2.1')
		expect(cgi_server).to have_received(:run).with(hash_including(bind: '192.0.2.1'))
		expect(rack_server).to have_received(:start).with(hash_including(Host: '192.0.2.1'))
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
