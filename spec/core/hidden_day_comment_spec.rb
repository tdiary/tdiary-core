require 'spec_helper'
require 'rack/test'
require 'tdiary/application'

describe 'comments of a hidden day' do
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

	let(:tree) { '' }

	before do
		conf = File.read(File.expand_path('../../fixtures/tdiary.conf.rack', __FILE__))
		conf.sub!(/^load_cgi_conf$/) { "@options['makerss.file'] = '#{work_data_dir}/index.rdf'\n@options['recent_comment3.tree'] = '#{tree}'\nload_cgi_conf" }
		File.write(work_conf, conf)
		FileUtils.mkdir_p work_data_dir
		FileUtils.cp_r File.expand_path('../../fixtures/just_installed.conf', __FILE__), File.join(work_data_dir, 'tdiary.conf')
		post_diary('20260105')
		post_diary('20260106')
		%w[20260105 20260106].each do |date|
			post '/', { 'date' => date, 'name' => "name#{date}", 'mail' => '', 'body' => "comment#{date}", 'comment' => 'submit' }
		end
	end

	after do
		FileUtils.rm_rf work_data_dir
		FileUtils.rm_f work_conf
	end

	def post_diary(date, params = { 'append' => 'append' })
		post '/update.rb', { 'old' => date, 'year' => date[0, 4], 'month' => date[4, 2], 'day' => date[6, 2], 'title' => "title#{date}", 'body' => 'text' }.merge(params), { 'HTTP_REFERER' => 'http://example.org/update.rb' }
	end

	def feed
		File.read(File.join(work_data_dir, 'index.rdf'))
	end

	def sidebar
		get '/'
		last_response.body[/<[ou]l class="recent-comment">.*?<\/[ou]l>/m]
	end

	['', 't'].each do |value|
		context "with recent_comment3.tree = '#{value}'" do
			let(:tree) { value }

			it 'are not in the feed and the sidebar until the day is shown' do
				expect(feed).to include 'comment20260105', 'comment20260106'
				expect(sidebar).to include 'name20260105', 'name20260106'

				post_diary('20260106', 'replace' => 'replace', 'hide' => 'true')
				expect(feed).to include 'comment20260105'
				expect(feed).not_to include '20260106'
				expect(sidebar).to include 'name20260105'
				expect(sidebar).not_to include '20260106'

				post_diary('20260106', 'replace' => 'replace')
				expect(feed).to include 'comment20260105', 'comment20260106'
				expect(sidebar).to include 'name20260105', 'name20260106'
			end
		end
	end

	it 'are removed from the feed when the feed is not updated' do
		post_diary('20260106', 'replace' => 'replace', 'hide' => 'true', 'makerss_update' => 'false')

		expect(feed).to include 'comment20260105'
		expect(feed).not_to include '20260106'
	end

	it 'are not added to the feed by showing them' do
		post_diary('20260106', 'replace' => 'replace', 'hide' => 'true')
		post '/update.rb', { 'year' => '2026', 'month' => '1', 'day' => '6', '1' => 'true', 'comment' => 'comment' }, { 'HTTP_REFERER' => 'http://example.org/update.rb' }

		expect(last_response.status).to be < 400
		expect(feed).not_to include '20260106'
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
