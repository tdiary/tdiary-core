require File.expand_path("../plugin_helper", __FILE__)
require "mail"
require "socket"

describe "comment_mail-smtp plugin" do
	let(:conf) { PluginFake::Config.new.tap {|conf| conf.plugin_path = "spec/fixtures/plugin" } }
	let(:plugin) do
		TDiary::Plugin.new(conf: conf, mode: "comment").tap {|plugin|
			plugin.define_singleton_method(:comment_mail_conf_label) { "" }
			plugin.load_plugin("misc/plugin/comment_mail-smtp.rb")
		}
	end
	let(:commands) { Queue.new }
	let(:server) { TCPServer.new("127.0.0.1", 0) }

	before do
		log = commands
		# a server without STARTTLS
		@thread = Thread.new(server) do |tcp|
			loop do
				socket = tcp.accept
				socket.write "220 test\r\n"
				while line = socket.gets
					log << line.chomp
					case line
					when /\AEHLO/ then socket.write "250-test\r\n250 AUTH PLAIN\r\n"
					when /\AAUTH/ then socket.write "235 ok\r\n"
					when /\ADATA/
						socket.write "354 go\r\n"
						nil until socket.gets == ".\r\n"
						socket.write "250 ok\r\n"
					when /\AQUIT/ then socket.write "221 bye\r\n"; break
					else socket.write "250 ok\r\n"
					end
				end
				socket.close
			end
		end
		allow(TCPSocket).to receive(:open).and_wrap_original {|open, _, port, *rest| open.call("127.0.0.1", port, *rest) }
		conf["comment_mail.smtp_port"] = server.addr[1]
	end

	after do
		@thread.kill
		server.close
	end

	def deliver(options)
		options.each {|key, value| conf["comment_mail.#{key}"] = value }
		plugin.__send__(:comment_mail, "From: a@example.com\r\nTo: b@example.com\r\nSubject: test\r\n\r\nbody", ["b@example.com"])
		Array.new(commands.size) { commands.pop }
	end

	let(:auth) { { user_name: "user", password: "pass", authentication: :plain } }

	it "needs STARTTLS to log in to another host" do
		expect { @sent = deliver(auth.merge(smtp_host: "smtp.example.com")) }.to output(/STARTTLS/).to_stderr
		expect(@sent.grep(/\A(AUTH|DATA)/)).to be_empty
	end

	it "logs in without STARTTLS when it is off" do
		sent = deliver(auth.merge(smtp_host: "smtp.example.com", starttls: false))
		expect(sent.grep(/\A(AUTH|DATA)/).size).to eq 2
	end

	it "logs in to the same host without STARTTLS" do
		expect(deliver(auth).grep(/\A(AUTH|DATA)/).size).to eq 2
	end

	it "sends a mail to another host without a login" do
		expect(deliver(smtp_host: "smtp.example.com").grep(/\A(AUTH|DATA)/)).to eq ["DATA"]
	end

	it "does not verify the certificate of the same host only" do
		modes = {}
		allow_any_instance_of(Mail::Message).to receive(:deliver) {|mail| modes[mail.delivery_method.settings[:address]] = mail.delivery_method.settings[:openssl_verify_mode] }
		deliver({})
		deliver(smtp_host: "smtp.example.com")
		expect(modes).to eq("localhost" => "none", "smtp.example.com" => nil)
	end
end

# Local Variables:
# mode: ruby
# indent-tabs-mode: t
# tab-width: 3
# ruby-indent-level: 3
# End:
# vim: ts=3
