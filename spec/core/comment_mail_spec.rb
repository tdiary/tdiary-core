require 'spec_helper'
require 'rack/test'
require 'tdiary/application'
require 'mail'

describe 'mail sent on a comment' do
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

	let(:delivered) { [] }
	let(:mail) { delivered.first }

	before do
		# the fixture selects comment_mail-smtp.rb
		conf = File.read(File.expand_path('../../fixtures/tdiary.conf.rack', __FILE__))
		conf.sub!(/^load_cgi_conf$/) { "@options['comment_mail.enable'] = true\n@options['comment_mail.sendhidden'] = true\n@author_mail = 'author@example.org'\nload_cgi_conf" }
		File.write(work_conf, conf)
		FileUtils.mkdir_p work_data_dir
		FileUtils.cp_r File.expand_path('../../fixtures/just_installed.conf', __FILE__), File.join(work_data_dir, 'tdiary.conf')
		post '/update.rb', { 'year' => '2026', 'month' => '1', 'day' => '6', 'title' => 'title', 'body' => "! section\nbody", 'append' => 'append' }, { 'HTTP_REFERER' => 'http://example.org/update.rb' }

		sent = delivered
		allow_any_instance_of(Mail::Message).to receive(:deliver) {|message| sent << message }
	end

	after do
		FileUtils.rm_rf work_data_dir
		FileUtils.rm_f work_conf
	end

	def post_comment(address)
		post '/', { 'date' => '20260106', 'name' => 'alice', 'mail' => address, 'body' => 'comment body', 'comment' => 'submit' }
	end

	it 'is from the address of the comment' do
		post_comment('alice+diary@example.com')

		expect(mail.from).to eq ['alice+diary@example.com']
		expect(mail.destinations).to eq ['author@example.org']
	end

	it 'is from the author when the comment has no address' do
		post_comment('')

		expect(mail.from).to eq ['author@example.org']
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
