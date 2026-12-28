require 'spec_helper'
require 'rack/test'
require 'tdiary/application'

describe 'comment to a day that is not shown' do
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

	def response_of(date, env = {})
		post_comment(date, {}, env)
		[last_response.status, last_response.headers, last_response.body]
	end

	before do
		post_diary('20260105', 'shown')
		post_diary('20260106', 'text')
		post '/update.rb', { 'old' => '20260106', 'year' => '2026', 'month' => '01', 'day' => '06', 'title' => 'title', 'body' => 'text', 'hide' => 'true', 'replace' => 'replace' }, { 'HTTP_REFERER' => 'http://example.org/update.rb' }
	end

	it 'answers the same for a hidden day and a day without a diary' do
		[{}, { 'HTTP_X_REQUESTED_WITH' => 'XMLHttpRequest' }].each do |env|
			hidden = response_of('20260106', env)
			expect(hidden[0]).to eq 404
			expect(response_of('20260107', env)).to eq hidden
		end
		expect(File.exist?(File.join(work_data_dir, '2026/202601.tdc'))).to be false
	end

	it 'saves a comment to a shown day' do
		post_comment('20260105')

		expect(last_response.status).to eq 303
		expect(File.read(File.join(work_data_dir, '2026/202601.tdc'))).to include 'comment body'
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
