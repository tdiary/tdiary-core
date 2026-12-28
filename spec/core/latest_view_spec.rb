require 'spec_helper'
require 'rack/test'
require 'tdiary/application'

describe 'latest view with a date' do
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

	def parser_caches
		Dir[File.join(work_data_dir, 'cache', '*.parser')].map {|f| File.basename(f, '.parser') }.sort
	end

	before do
		post_diary('20250310', 'oldest text')
		post_diary('20260105', 'middle text')
		post_diary('20261007', 'newest text')
	end

	it 'reads only the months that have diaries' do
		%w[20261231-30 20160101-1].each do |date|
			get "/?date=#{date}"

			expect(last_response.status).to eq 200
			expect(parser_caches).to eq %w[202503 202601 202610]
		end
	end

	it 'collects the days before the date across the months without diaries' do
		get '/?date=20261231-30'

		expect(last_response.body).to include 'oldest text', 'middle text', 'newest text'
	end

	it 'starts from the date and stops at the limit' do
		get '/?date=20260201-1'

		expect(last_response.body).to include 'middle text'
		expect(last_response.body).not_to include 'oldest text'
		expect(last_response.body).not_to include 'newest text'
		expect(last_response.body).to include '?date=20250310-1', '?date=20261007-1'
	end

	it 'does not leave files for a month without diaries' do
		get '/?date=202701'

		expect(parser_caches).to eq %w[202503 202601 202610]
		expect(Dir.exist?(File.join(work_data_dir, '2027'))).to be false
	end

	it 'keeps the rendered caches when a month without diaries is read' do
		get '/'
		rendered = Dir[File.join(work_data_dir, 'cache', '*.rb')].sort
		expect(rendered).not_to be_empty

		2.times { get '/?date=202701' }
		expect(Dir[File.join(work_data_dir, 'cache', '*.rb')]).to include(*rendered)
	end

	it 'removes the rendered caches when a parser cache is made again' do
		get '/'
		rendered = File.join(work_data_dir, 'cache', 'stale.rb')
		FileUtils.touch rendered
		FileUtils.rm File.join(work_data_dir, 'cache', '202610.parser')

		get '/?date=20261007'
		expect(File.exist?(rendered)).to be false
	end

	it 'ignores an empty diary file' do
		FileUtils.mkdir_p File.join(work_data_dir, '2027')
		FileUtils.touch File.join(work_data_dir, '2027', '202701.td2')
		get '/'

		expect(last_response.body).to include 'newest text'
		expect(File.exist?(File.join(work_data_dir, '2027', '202701.td2'))).to be true
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
