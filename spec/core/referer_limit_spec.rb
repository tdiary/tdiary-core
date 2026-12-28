require 'spec_helper'
require 'rack/test'
require 'tdiary/application'

describe 'referers saved in a day' do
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

	let(:referer_file) { File.join(work_data_dir, '2026/20260105.tdr') }
	let(:volatile_file) { File.join(work_data_dir, 'volatile.tdr') }

	before do
		post_diary('20260105', 'text')
		post_diary('20260210', 'text')
		allow(Resolv).to receive(:getaddress).and_raise(Resolv::ResolvError)
		allow(IPSocket).to receive(:getaddress).and_raise(SocketError)
	end

	def visit(referer)
		get '/?date=20260105', {}, { 'HTTP_REFERER' => referer }
		expect(last_response.status).to eq 200
	end

	def write_referers(file, count)
		lines = (1..count).map {|i| "1 http://ref.example.com/#{i}\n" }.join
		File.write(file, "TDIARY2.01.00\nDate: 20260105\n\n#{lines}.\n")
	end

	it 'saves a referer and counts it' do
		2.times { visit('http://ref.example.com/page') }

		expect(File.read(referer_file)).to include "2 http://ref.example.com/page\n"
		expect(File.read(volatile_file)).to include "2 http://ref.example.com/page\n"
	end

	it 'does not save a long referer' do
		visit("http://ref.example.com/#{'a' * 512}")

		expect(Dir[File.join(work_data_dir, '**/*.{tdr,parser}')].map {|file| File.binread(file) }.join).not_to include 'ref.example.com'
	end

	it 'keeps the referers over the limit and adds no new one' do
		write_referers(referer_file, 1001)
		write_referers(volatile_file, 1001)
		visit('http://ref.example.com/new')
		visit('http://ref.example.com/1')

		[referer_file, volatile_file].each do |file|
			saved = File.read(file)
			expect(saved.scan('http://').size).to eq 1001
			expect(saved).to include "2 http://ref.example.com/1\n"
			expect(saved).not_to include '/new'
		end
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
