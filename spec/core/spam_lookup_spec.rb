require 'spec_helper'
require 'rack/test'
require 'tdiary/application'

describe 'DNSBL lookups of the spam filter' do
	include Rack::Test::Methods

	def app
		@app ||= Rack::Builder.new do
			map '/' do
				run TDiary::Dispatcher.index
			end

			map '/update.rb' do
				run TDiary::Dispatcher.update
			end
		end
	end

	let(:work_conf) { File.expand_path('../../../tdiary.conf', __FILE__) }
	let(:work_data_dir) { File.expand_path('../../../tmp/data', __FILE__) }

	before do
		FileUtils.cp_r File.expand_path('../../fixtures/tdiary.conf.rack', __FILE__), work_conf
		FileUtils.mkdir_p work_data_dir
		FileUtils.cp_r File.expand_path('../../fixtures/just_installed.conf', __FILE__), File.join(work_data_dir, 'tdiary.conf')
	end

	after do
		FileUtils.rm_rf work_data_dir
		FileUtils.rm_f work_conf
	end

	def post_diary(date, body)
		post '/update.rb', { 'year' => date[0, 4], 'month' => date[4, 2], 'day' => date[6, 2], 'title' => 'title', 'body' => body, 'append' => 'append' }, { 'HTTP_REFERER' => 'http://example.org/update.rb' }
	end

	def post_comment(date, params = {}, env = {})
		post '/', { 'date' => date, 'name' => 'alice', 'mail' => '', 'body' => 'comment body', 'comment' => 'submit' }.merge(params), env
	end

	let(:lookups) { [] }
	let(:comment_file) { File.join(work_data_dir, '2026/202601.tdc') }

	before do
		post_diary('20260105', 'text')
		names = lookups
		allow(Resolv).to receive(:getaddress) {|name| names << name; raise Resolv::ResolvError unless name.start_with?('listed.'); '127.0.0.2' }
		allow(IPSocket).to receive(:getaddress) {|name| names << name; raise SocketError }
		set_option("@options.delete('spamfilter.max_uris')")
	end

	def urls(hosts)
		hosts.map {|host| "http://#{host}/" }.join("\n")
	end

	def set_option(line)
		File.write(work_conf, File.read(work_conf).sub(/^load_cgi_conf$/) { "#{line}\nload_cgi_conf" })
	end

	it 'looks up a host once' do
		post_comment('20260105', 'body' => urls(%w[a.example a.example b.example]))

		expect(lookups).not_to be_empty
		expect(lookups).to eq lookups.uniq
		expect(File.read(comment_file)).to include 'b.example'
	end

	it 'looks up a limited number of hosts' do
		post_comment('20260105', 'body' => urls((1..11).map {|i| "h#{i}.example" }))

		expect(lookups.map {|name| name[/\Ah\d+/] }.uniq.size).to eq 10
		expect(File.read(comment_file)).to include 'h11.example', 'Visible: false'
	end

	it 'shows a comment with hosts up to the limit' do
		post_comment('20260105', 'body' => urls((1..10).map {|i| "h#{i}.example" }))

		expect(File.read(comment_file)).to include 'h10.example', 'Visible: true'
	end

	it 'shows a comment with many hosts when no DNSBL is set' do
		set_option("@options['spamlookup.domain.list'] = @options['spamlookup.ip.list'] = ''")
		post_comment('20260105', 'body' => urls((1..11).map {|i| "h#{i}.example" }))

		expect(lookups).to be_empty
		expect(File.read(comment_file)).to include 'h11.example', 'Visible: true'
	end

	it 'does not save a comment with a listed host' do
		post_comment('20260105', 'body' => urls(%w[a.example listed.example]))

		expect(File.exist?(comment_file)).to be false
	end

	it 'hides a comment with too many URIs without a lookup' do
		set_option("@options['spamfilter.max_uris'] = '1'")
		post_comment('20260105', 'body' => urls(%w[a.example b.example]))

		expect(lookups).to be_empty
		expect(File.read(comment_file)).to include 'Visible: false'
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
