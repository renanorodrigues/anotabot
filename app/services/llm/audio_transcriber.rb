require 'securerandom'
require 'json'

module Llm
  class AudioTranscriber
    def initialize(
      whisper_url: ENV.fetch('WHISPER_API_URL', 'http://whisper:10300'),
      model: ENV.fetch('WHISPER_MODEL', 'small'),
      language: 'pt'
    )
      # Parse da URL para extrair host e porta
      uri = URI(whisper_url)
      @host = uri.host
      @port = uri.port
      @model = model
      @language = language
    end

    def transcribe(audio_file_path)
      Rails.logger.info("[AudioTranscriber] Iniciando transcrição com WyomingWhisperClient")
      Rails.logger.info("[AudioTranscriber] Host: #{@host}, Port: #{@port}, Model: #{@model}")
      
      client = WyomingWhisperClient.new(
        host: @host,
        port: @port,
        model: @model,
        language: @language
      )
      
      text = client.transcribe(audio_file_path)
      Rails.logger.info("[AudioTranscriber] Transcrição concluída")
      
      raise StandardError, 'A transcrição de áudio retornou vazia.' if text.blank?

      text
    rescue StandardError => e
      Rails.logger.error("[AudioTranscriber] Falha na transcrição: #{e.message}")
      raise
    end
  end
end
