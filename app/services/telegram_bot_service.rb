require 'digest/md5'
require 'json'
require 'open-uri'
require 'tempfile'
require 'telegram/bot'

class TelegramBotService
  CACHE_TTL = 24.hours

  def self.start_polling
    token = ENV.fetch('BOT_TOKEN')
    Rails.logger.info('Iniciando polling do AnotaBot...')

    Telegram::Bot::Client.run(token) do |bot|
      bot.listen do |message|
        next unless message.is_a?(Telegram::Bot::Types::Message)

        process_message(bot, message)
      end
    end
  end

  def self.process_message(bot, message)
    Rails.logger.info("[TelegramBotService] Recebida mensagem do chat #{message.chat.id}")
    Rails.logger.info("[TelegramBotService] Tipo de mensagem - text: #{message.text.present?}, voice: #{message.voice.present?}, audio: #{message.audio.present?}")

    if message.text.present?
      Rails.logger.info("[TelegramBotService] Processando texto: #{message.text[0..100]}")
      processar_texto(bot, message, message.text)
    elsif message.voice.present? || message.audio.present?
      Rails.logger.info("[TelegramBotService] Processando arquivo de áudio")
      texto_audio = transcrever_audio(bot, message)
      Rails.logger.info("[TelegramBotService] Áudio transcrito: #{texto_audio[0..100]}")
      processar_texto(bot, message, texto_audio)
    else
      Rails.logger.warn("[TelegramBotService] Formato de mensagem não suportado")
      send_message(bot, message.chat.id, 'Por favor, envie um texto ou arquivo de áudio.')
    end
  rescue StandardError => e
    Rails.logger.error("[TelegramBotService] Falha ao processar mensagem: #{e.message}")
    Rails.logger.error("[TelegramBotService] Stack trace: #{e.backtrace.first(5).join("\n")}")
    send_message(bot, message.chat.id, 'Não foi possível processar sua solicitação.')
  end

  def self.transcrever_audio(bot, message)
    file_id = message.voice&.file_id || message.audio&.file_id
    Rails.logger.info("[TelegramBotService] File ID do áudio: #{file_id}")
    raise 'Arquivo de áudio ausente na mensagem.' if file_id.blank?

    file_info = bot.api.get_file(file_id: file_id)
    file_path = file_info.file_path
    Rails.logger.info("[TelegramBotService] File path obtido: #{file_path}")
    raise 'Não foi possível obter o caminho do arquivo de áudio no Telegram.' if file_path.blank?

    Tempfile.create(['anotabot-audio', File.extname(file_path)]) do |tempfile|
      Rails.logger.info("[TelegramBotService] Baixando áudio para arquivo temporário: #{tempfile.path}")
      download_telegram_file(file_path, tempfile)
      Rails.logger.info("[TelegramBotService] Áudio baixado, tamanho: #{File.size(tempfile.path)} bytes")
      
      Rails.logger.info("[TelegramBotService] Iniciando transcrição via AudioTranscriber")
      resultado = Llm::AudioTranscriber.new.transcribe(tempfile.path)
      Rails.logger.info("[TelegramBotService] Transcrição concluída com sucesso")
      
      resultado
    end
  rescue StandardError => e
    Rails.logger.error("[TelegramBotService] Falha na transcrição de áudio: #{e.message}")
    Rails.logger.error("[TelegramBotService] Stack trace: #{e.backtrace.first(5).join("\n")}")
    raise
  end

  def self.processar_texto(bot, message, texto)
    Rails.logger.info("[TelegramBotService] Processando texto: '#{texto[0..100]}...'")
    cache_key_val = cache_key(texto)
    Rails.logger.info("[TelegramBotService] Cache key: #{cache_key_val}")
    
    resposta = Rails.cache.fetch(cache_key_val, expires_in: CACHE_TTL) do
      Rails.logger.info("[TelegramBotService] Cache miss - chamando Llm::RecipeOrchestrator")
      resultado = Llm::RecipeOrchestrator.new.process(texto)
      Rails.logger.info("[TelegramBotService] Resposta do orchestrator: #{resultado.inspect[0..200]}")
      resultado
    end

    Rails.logger.info("[TelegramBotService] Enviando resposta para o chat")
    send_message(bot, message.chat.id, formatar_resposta_ia(resposta))
  end

  def self.formatar_resposta_ia(resposta)
    normalized = normalize_response(resposta)

    if normalized.is_a?(Array)
      return 'Não encontrei receitas.' if normalized.empty?

      return "Receitas encontradas:\n#{format_recipe_list(normalized)}"
    end

    return "Erro: #{normalized[:erro]}" if normalized[:erro].present?
    return normalized[:resposta].to_s if normalized[:resposta].present?

    if normalized[:nome].present?
      "Receita salva!\nNome: #{normalized[:nome]}\nDescrição: #{normalized[:descricao]}"
    else
      'Solicitação processada.'
    end
  end

  def self.download_telegram_file(file_path, tempfile)
    token = ENV.fetch('BOT_TOKEN')
    url = "https://api.telegram.org/file/bot#{token}/#{file_path}"

    URI.open(url, 'rb') do |audio_stream|
      IO.copy_stream(audio_stream, tempfile)
    end

    tempfile.flush
  end
  private_class_method :download_telegram_file

  def self.format_recipe_list(receitas)
    receitas.map do |receita|
      nome = receita[:nome] || 'Sem nome'
      descricao = receita[:descricao] || 'Sem descrição'
      "- #{nome}: #{descricao}"
    end.join("\n")
  end
  private_class_method :format_recipe_list

  def self.cache_key(texto)
    "receita_query_#{Digest::MD5.hexdigest(texto.to_s.downcase.strip)}"
  end
  private_class_method :cache_key

  def self.send_message(bot, chat_id, text)
    bot.api.send_message(chat_id: chat_id, text: text)
  end
  private_class_method :send_message

  def self.normalize_response(resposta)
    case resposta
    when Hash
      resposta.deep_symbolize_keys
    when Array
      resposta.map { |item| item.is_a?(Hash) ? item.deep_symbolize_keys : item }
    when String
      parse_string_response(resposta)
    else
      { resposta: resposta.to_s }
    end
  end
  private_class_method :normalize_response

  def self.parse_string_response(texto)
    parsed = JSON.parse(texto)
    normalize_response(parsed)
  rescue JSON::ParserError
    { resposta: texto }
  end
  private_class_method :parse_string_response
end
