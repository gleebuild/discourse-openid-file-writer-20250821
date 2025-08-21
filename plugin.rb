# frozen_string_literal: true
# name: discourse-openid-file-writer-20250821
# about: Rack middleware that writes one line to public/openid.txt on every homepage GET
# version: 0.1.1
# authors: GleeBuild + ChatGPT
# required_version: 3.0.0

after_initialize do
  class ::OpenidFileWriterMiddleware
    def initialize(app)
      @app = app
    end

    def call(env)
      status, headers, body = @app.call(env)
      begin
        if env['REQUEST_METHOD'] == 'GET'
          path_info = env['PATH_INFO'].to_s
          if path_info == '/' || path_info == '' # homepage only
            path = Rails.root.join('public', 'openid.txt')
            FileUtils.mkdir_p(File.dirname(path)) rescue nil
            begin
              FileUtils.touch(path) unless File.exist?(path)
            rescue; end
            line = {
              ts: Time.now.utc.iso8601,
              ua: env['HTTP_USER_AGENT'].to_s,
              ip: env['HTTP_X_FORWARDED_FOR'].to_s.split(',').first || env['REMOTE_ADDR'].to_s,
              path: path_info
            }.to_json
            File.open(path, 'a') { |f| f.puts(line) } rescue nil
            begin; File.chmod(0644, path); rescue; end
          end
        end
      rescue => e
        Rails.logger.warn("[openid_mid] #{e.class}: #{e.message}")
      end
      [status, headers, body]
    end
  end

  Discourse::Application.middleware.use ::OpenidFileWriterMiddleware

  # add a simple route to force write (for debugging)
  Discourse::Application.routes.append do
    get '/__write' => 'list#latest', constraints: lambda { |req|
      begin
        path = Rails.root.join('public', 'openid.txt')
        FileUtils.mkdir_p(File.dirname(path)) rescue nil
        File.open(path, 'a') { |f| f.puts({ts: Time.now.utc.iso8601, tag: '__write'}.to_json) } rescue nil
        true
      rescue; true; end
    }
  end
end
