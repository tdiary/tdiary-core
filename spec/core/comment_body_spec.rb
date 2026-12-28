require 'spec_helper'
require 'rack/test'
require 'tdiary/application'

describe 'body of a comment' do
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

	before do
		post_diary('20260105', 'day 5')
		post_diary('20260106', 'day 6')
	end

	# the parser cache is made again from the text files when tDiary is updated
	def drop_parser_cache
		Dir.glob(File.join(work_data_dir, 'cache/*.parser*')).each {|file| File.delete(file) }
	end

	it 'is the same after the parser cache is made again' do
		post_comment('20260106', 'body' => "first line\nsecond line")

		drop_parser_cache
		get '/?date=20260106'
		expect(last_response.body.scan('<span class="commentator">').size).to eq 1
		expect(last_response.body).to include 'first line', 'second line'
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
