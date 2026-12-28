require 'spec_helper'
require 'rack/test'
require 'tdiary/application'

describe 'URL of the site in the files made on a comment' do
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

	def feed
		File.read(File.join(work_data_dir, 'index.rdf'))
	end

	def feed_links
		feed.scan(/<link>(.*?)<\/link>/).flatten.map {|link| link[%r|\Ahttps?://[^/]+/|] }.uniq
	end

	before do
		File.write(work_conf, File.read(work_conf).sub(/^load_cgi_conf$/) { "#{conf_line}\nload_cgi_conf" })
	end

	def comment_from(host)
		post_comment('20260105', {}, { 'HTTP_HOST' => host, 'SERVER_NAME' => host })
		expect(last_response.status).to eq 303
	end

	context 'without base_url' do
		let(:conf_line) { "@options['makerss.file'] = '#{work_data_dir}/index.rdf'" }

		it 'is the URL of the last update' do
			post_diary('20260105', 'text')
			comment_from('www.example.org')
			expect(feed).to include 'comment body'
			expect(feed_links).to eq ['http://example.org/']

			post '/update.rb', { 'old' => '20260105', 'year' => '2026', 'month' => '01', 'day' => '05', 'title' => 'title', 'body' => 'new text', 'replace' => 'replace' }, { 'HTTP_REFERER' => 'http://moved.example.org/update.rb', 'HTTP_HOST' => 'moved.example.org', 'SERVER_NAME' => 'moved.example.org' }
			comment_from('www.example.org')
			expect(feed_links).to eq ['http://moved.example.org/']
		end
	end

	context 'with base_url' do
		let(:conf_line) { "@options['makerss.file'] = '#{work_data_dir}/index.rdf'\n@options['base_url'] = 'http://diary.example.net/'" }

		it 'is the option' do
			post '/update.rb', { 'year' => '2026', 'month' => '01', 'day' => '05', 'title' => 'title', 'body' => 'text', 'append' => 'append' }, { 'HTTP_REFERER' => 'http://diary.example.net/update.rb' }
			comment_from('www.example.org')
			expect(feed).to include 'comment body'
			expect(feed_links).to eq ['http://diary.example.net/']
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
