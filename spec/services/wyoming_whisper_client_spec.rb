require 'rails_helper'

RSpec.describe WyomingWhisperClient do
  let(:host) { 'localhost' }
  let(:port) { 10_300 }
  let(:model) { 'small' }
  let(:language) { 'pt' }
  let(:client) { described_class.new(host: host, port: port, model: model, language: language) }
  let(:audio_file_path) { Rails.root.join('spec/fixtures/files/sample_pcm.raw').to_s }

  before do
    FileUtils.mkdir_p(Rails.root.join('spec/fixtures/files'))
    # Criar arquivo PCM dummy (16-bit, 16kHz, mono)
    File.binwrite(audio_file_path, "\x00\x00" * 1000)
  end

  after do
    File.delete(audio_file_path) if File.exist?(audio_file_path)
  end

  describe '#transcribe' do
    it 'levanta erro quando conexão é recusada' do
      allow(TCPSocket).to receive(:new).and_raise(Errno::ECONNREFUSED)

      expect { client.transcribe(audio_file_path) }
        .to raise_error(StandardError, /Não foi possível conectar ao serviço Whisper/)
    end

    it 'levanta erro quando ocorre timeout' do
      allow(TCPSocket).to receive(:new).and_raise(Errno::ETIMEDOUT)

      expect { client.transcribe(audio_file_path) }
        .to raise_error(StandardError, /Timeout ao comunicar com serviço Whisper/)
    end

    it 'levanta erro quando IO::TimeoutError ocorre' do
      sock_mock = double('TCPSocket')
      allow(TCPSocket).to receive(:new).and_return(sock_mock)
      allow(sock_mock).to receive(:setsockopt)
      allow(sock_mock).to receive(:send)
      allow(sock_mock).to receive(:recv).and_raise(IO::TimeoutError)
      allow(sock_mock).to receive(:close)

      expect { client.transcribe(audio_file_path) }
        .to raise_error(StandardError, /Timeout ao comunicar com serviço Whisper/)
    end
  end

  describe '#initialize' do
    it 'configura parâmetros corretamente' do
      client_custom = described_class.new(
        host: 'custom-whisper',
        port: 9000,
        model: 'base',
        language: 'en'
      )

      expect(client_custom.instance_variable_get(:@host)).to eq('custom-whisper')
      expect(client_custom.instance_variable_get(:@port)).to eq(9000)
      expect(client_custom.instance_variable_get(:@model)).to eq('base')
      expect(client_custom.instance_variable_get(:@language)).to eq('en')
    end

    it 'usa valores padrão corretamente' do
      client_default = described_class.new

      expect(client_default.instance_variable_get(:@host)).to eq('whisper')
      expect(client_default.instance_variable_get(:@port)).to eq(10300)
      expect(client_default.instance_variable_get(:@model)).to eq('small')
      expect(client_default.instance_variable_get(:@language)).to eq('pt')
    end
  end
end
