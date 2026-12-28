require 'spec_helper'
require 'rack/test'
require 'tdiary/application'

describe 'links of TrackBacks and Pingbacks' do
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
		conf = File.read(File.expand_path('../../fixtures/tdiary.conf.rack', __FILE__))
		conf.sub!('recent_list.rb') { "recent_list.rb\npb-show.rb\ntb-show.rb" }
		File.write(work_conf, conf)
		FileUtils.mkdir_p work_data_dir
		FileUtils.cp_r File.expand_path('../../fixtures/just_installed.conf', __FILE__), File.join(work_data_dir, 'tdiary.conf')
		post '/update.rb', { 'year' => '2026', 'month' => '1', 'day' => '6', 'title' => 'title', 'body' => 'text', 'append' => 'append' }, { 'HTTP_REFERER' => 'http://example.org/update.rb' }
	end

	after do
		FileUtils.rm_rf work_data_dir
		FileUtils.rm_f work_conf
	end

	def comment_as(name, body, env = {})
		post '/', { 'date' => '20260106', 'name' => name, 'mail' => '', 'body' => body, 'comment' => 'submit' }
		get '/', { 'date' => '20260106' }, env
		expect(last_response.status).to eq 200
		last_response.body
	end

	it 'links a web page' do
		html = comment_as('TrackBack', "http://a.example/\nblog\ntitle\nexcerpt")
		expect(html).to include '<a href="http://a.example/">blog:title</a>'

		html = comment_as('Pingback', "https://b.example/\nhttp://example.org/")
		expect(html).to include '<a href="https://b.example/">https://b.example/</a> to <a href="http://example.org/">http://example.org/</a>'
	end

	it 'does not link other text' do
		html = comment_as('TrackBack', "ftp://a.example/\nblog\ntitle\nexcerpt")
		expect(html).to include '<span class="commentator trackbackblog">blog:title</span>'

		html = comment_as('Pingback', "ftp://b.example/\nftp://c.example/")
		expect(html).to include 'ftp://b.example/ to ftp://c.example/'
	end

	it 'shows a Pingback of a line to a crawler' do
		html = comment_as('Pingback', 'https://b.example/', { 'HTTP_USER_AGENT' => 'examplebot' })
		expect(html).to include '>https://b.example/ to <'
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
