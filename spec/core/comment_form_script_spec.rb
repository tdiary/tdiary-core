require 'spec_helper'
require 'rack/test'
require 'tdiary/application'

describe 'comment form written by JavaScript on an old day' do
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

	before do
		conf = File.read(work_conf)
		File.write(work_conf, conf.sub(/^load_cgi_conf$/) { "@options['spamfilter.date_limit'] = '7'\nload_cgi_conf" })
		post_diary('20260105', 'text')
	end

	def form_html
		script = last_response.body[/getElementById\('comment-form-section'\)\.innerHTML = (.*);$/, 1]
		JSON.parse(script)
	end

	it 'contains the form' do
		get '/?date=20260105'

		expect(form_html).to include '<form class="comment"'
		expect(form_html).to include '</form>'
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
