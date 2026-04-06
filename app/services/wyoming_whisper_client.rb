require "socket"
require "json"
require "logger"
require "open3"

class WyomingWhisperClient
  DEFAULT_SAMPLE_RATE = 16000
  DEFAULT_WIDTH = 2 # 16-bit = 2 bytes
  DEFAULT_CHANNELS = 1
  READ_TIMEOUT = 120
  CONNECT_TIMEOUT = 10

  def initialize(host: "whisper", port: 10300, model: "small", language: "pt", logger: nil)
    @host = host
    @port = port
    @model = model
    @language = language
    @logger = logger || Rails.logger
  end

  def transcribe(audio_file_path)
    sock = nil
    begin
      @logger.info("[WyomingWhisperClient] Conectando a #{@host}:#{@port}")
      sock = TCPSocket.new(@host, @port, connect_timeout: CONNECT_TIMEOUT)
      sock.setsockopt(Socket::SOL_SOCKET, Socket::SO_RCVTIMEO, [ READ_TIMEOUT, 0 ].pack("l_l_"))

      # Handshake
      describe = build_frame("describe", {})
      sock.send(describe, 0)
      response = read_frame(sock)
      @logger.info("[WyomingWhisperClient] Handshake recebido: #{response['type']}")

      # Iniciar transcrição com idioma explícito
      transcribe_data = { name: @model }
      transcribe_data[:language] = @language if @language.present? && @language != "auto"
      @logger.info("[WyomingWhisperClient] Iniciando transcrição com modelo #{@model}, idioma: #{@language}")

      transcribe_frame = build_frame("transcribe", transcribe_data)
      sock.send(transcribe_frame, 0)

      # Converter áudio para PCM se necessário
      pcm_data = convert_to_pcm(audio_file_path)

      # Enviar início do áudio
      audio_start = build_frame(
        "audio-start",
        {
          rate: DEFAULT_SAMPLE_RATE,
          width: DEFAULT_WIDTH,
          channels: DEFAULT_CHANNELS,
          timestamp: 0
        }
      )
      sock.send(audio_start, 0)

      # Enviar chunks de áudio
      chunk_size = 4096
      offset = 0
      while offset < pcm_data.bytesize
        chunk = pcm_data.byteslice(offset, chunk_size)
        audio_chunk_frame = build_frame(
          "audio-chunk",
          {
            rate: DEFAULT_SAMPLE_RATE,
            width: DEFAULT_WIDTH,
            channels: DEFAULT_CHANNELS,
            timestamp: 0
          },
          chunk
        )
        sock.send(audio_chunk_frame, 0)
        offset += chunk_size
      end

      # Parar envio de áudio
      audio_stop = build_frame("audio-stop", {})
      sock.send(audio_stop, 0)

      # Ler resposta
      @logger.info("[WyomingWhisperClient] Aguardando transcrição...")
      transcript = read_transcription(sock)
      @logger.info("[WyomingWhisperClient] Transcrição recebida: #{transcript[0..100]}")

      transcript
    ensure
      sock&.close
    end
  rescue Errno::ECONNREFUSED => e
    @logger.error("[WyomingWhisperClient] Conexão recusada: #{e.message}")
    raise StandardError, "Não foi possível conectar ao serviço Whisper em #{@host}:#{@port}"
  rescue Errno::ETIMEDOUT, IO::TimeoutError => e
    @logger.error("[WyomingWhisperClient] Timeout na conexão: #{e.message}")
    raise StandardError, "Timeout ao comunicar com serviço Whisper"
  rescue StandardError => e
    @logger.error("[WyomingWhisperClient] Erro na transcrição: #{e.message}")
    @logger.error("[WyomingWhisperClient] Stack: #{e.backtrace.first(3).join("\n")}")
    raise
  end

  private

  def build_frame(type, data, payload = "")
    header = {
      type: type,
      data: data,
      data_length: 0,
      payload_length: payload.bytesize
    }

    header_line = header.to_json + "\n"
    header_line.encode("UTF-8") + payload
  end

  def read_frame(sock)
    header_line = read_line(sock)
    header = JSON.parse(header_line)

    data_length = header["data_length"] || 0
    payload_length = header["payload_length"] || 0

    extra_data = ""
    if data_length > 0
      extra_data = read_exact(sock, data_length)
      header["data"] = header.fetch("data", {}).merge(JSON.parse(extra_data))
    end

    payload = ""
    if payload_length > 0
      payload = read_exact(sock, payload_length)
    end

    header
  end

  def read_line(sock)
    buffer = +""
    loop do
      char = sock.recv(1)
      raise "Connection closed while reading header" if char.empty?
      buffer << char
      break if char == "\n"
    end
    buffer.chomp
  end

  def read_exact(sock, length)
    data = +""
    while data.bytesize < length
      chunk = sock.recv(length - data.bytesize)
      raise "Connection closed while reading data" if chunk.empty?
      data << chunk
    end
    data
  end

  def read_transcription(sock)
    loop do
      frame = read_frame(sock)
      case frame["type"]
      when "transcript"
        text = frame.dig("data", "text")
        return text.to_s.strip
      when "transcript-chunk"
        # Acumular chunks se estiver em modo streaming
        continue
      when "error"
        raise StandardError, "Erro do Whisper: #{frame.dig('data', 'text') || 'unknown'}"
      else
        @logger.debug("[WyomingWhisperClient] Frame ignorado: #{frame['type']}")
      end
    end
  end

  def convert_to_pcm(audio_file_path)
    # Tentar usar ffmpeg se disponível, senão ler diretamente
    if system("ffmpeg -version > /dev/null 2>&1")
      stdout, stderr, status = Open3.capture3(
        "ffmpeg", "-i", audio_file_path,
        "-ar", DEFAULT_SAMPLE_RATE.to_s,
        "-ac", DEFAULT_CHANNELS.to_s,
        "-sample_fmt", "s16",
        "-f", "s16le",
        "-"
      )
      return stdout if status.success? && !stdout.empty?
    end

    # Fallback: tentar ler o arquivo diretamente (funciona para WAV/PCM)
    File.binread(audio_file_path)
  end
end
