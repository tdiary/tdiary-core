require 'spec_helper'
require 'rack/test'
require 'tdiary/application'

describe 'preferences page' do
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

	def key_field
		CGI.unescapeHTML(last_response.body[/name="conf" value="([^"]*)"/, 1])
	end

	it 'shows the page of a key' do
		get '/update.rb', { 'conf' => 'default' }

		expect(last_response.status).to eq 200
		expect(key_field).to eq 'default'
		expect(last_response.body).to include 'name="html_title"'
	end

	it 'shows the form for a key of some words' do
		get '/update.rb', { 'conf' => 'Open Graph Protocol' }

		expect(last_response.status).to eq 200
		expect(key_field).to eq 'Open Graph Protocol'
		expect(last_response.body).to include '<form id="conf-form"'
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
