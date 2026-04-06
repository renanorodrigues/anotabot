RubyLLM.configure do |config|
  config.ollama_api_base = ENV.fetch('OLLAMA_API_BASE', 'http://localhost:11434/v1')
  config.ollama_api_key = ENV['OLLAMA_API_KEY'] if ENV['OLLAMA_API_KEY'].present?
  config.default_model = ENV.fetch('OLLAMA_TEXT_MODEL', 'qwen3:1.7b')
  config.default_transcription_model = ENV.fetch('OLLAMA_SPEECH_TEXT_MODEL', 'karanchopda333/whisper:latest')
end
