require 'rails_helper'

RSpec.describe Llm::AudioTranscriber do
  let(:whisper_host) { 'whisper' }
  let(:whisper_port) { 10300 }
  let(:whisper_url) { "http://#{whisper_host}:#{whisper_port}" }
  let(:transcriber) { described_class.new(whisper_url: whisper_url) }
  let(:audio_file_path) { Rails.root.join('spec/fixtures/files/sample.ogg').to_s }

  before do
    FileUtils.mkdir_p(Rails.root.join('spec/fixtures/files'))
    File.write(audio_file_path, 'fake-audio-content')
  end

  after do
    File.delete(audio_file_path) if File.exist?(audio_file_path)
  end

  describe '#transcribe' do
    context 'quando o serviço Whisper responde com sucesso' do
      let(:wyoming_client_mock) { double('WyomingWhisperClient') }

      before do
        allow(WyomingWhisperClient).to receive(:new).and_return(wyoming_client_mock)
        allow(wyoming_client_mock).to receive(:transcribe).and_return('Quero registrar uma receita de crepioca')
      end

      it 'retorna o texto transcrito' do
        result = transcriber.transcribe(audio_file_path)
        expect(result).to eq('Quero registrar uma receita de crepioca')
      end

      it 'chama o WyomingWhisperClient com parâmetros corretos' do
        expect(WyomingWhisperClient).to receive(:new).with(
          host: whisper_host,
          port: whisper_port,
          model: 'small',
          language: 'pt'
        )
        expect(wyoming_client_mock).to receive(:transcribe).with(audio_file_path)
        
        transcriber.transcribe(audio_file_path)
      end
    end

    context 'quando usa variáveis de ambiente do Docker Compose' do
      let(:docker_whisper_url) { 'http://whisper:10300' }
      let(:transcriber) { described_class.new(whisper_url: docker_whisper_url) }
      let(:wyoming_client_mock) { double('WyomingWhisperClient') }

      before do
        allow(WyomingWhisperClient).to receive(:new).and_return(wyoming_client_mock)
        allow(wyoming_client_mock).to receive(:transcribe).and_return('Texto transcrito via Docker')
      end

      it 'conecta corretamente ao serviço whisper do Docker Compose' do
        result = transcriber.transcribe(audio_file_path)
        expect(result).to eq('Texto transcrito via Docker')
        expect(WyomingWhisperClient).to have_received(:new).with(
          hash_including(host: 'whisper', port: 10300)
        )
      end
    end

    context 'quando usa valores padrão das variáveis de ambiente' do
      let(:wyoming_client_mock) { double('WyomingWhisperClient') }

      it 'usa WHISPER_API_URL e WHISPER_MODEL do ENV quando não fornecidos' do
        original_url = ENV['WHISPER_API_URL']
        original_model = ENV['WHISPER_MODEL']

        begin
          ENV['WHISPER_API_URL'] = 'http://env-whisper:10300'
          ENV['WHISPER_MODEL'] = 'base'

          transcriber_env = described_class.new

          allow(WyomingWhisperClient).to receive(:new).and_return(wyoming_client_mock)
          allow(wyoming_client_mock).to receive(:transcribe).and_return('Transcrito via ENV')

          result = transcriber_env.transcribe(audio_file_path)
          expect(result).to eq('Transcrito via ENV')
          
          expect(WyomingWhisperClient).to have_received(:new).with(
            hash_including(host: 'env-whisper', model: 'base')
          )
        ensure
          ENV['WHISPER_API_URL'] = original_url
          ENV['WHISPER_MODEL'] = original_model
        end
      end
    end

    context 'quando o serviço Whisper retorna texto vazio' do
      let(:wyoming_client_mock) { double('WyomingWhisperClient') }

      before do
        allow(WyomingWhisperClient).to receive(:new).and_return(wyoming_client_mock)
        allow(wyoming_client_mock).to receive(:transcribe).and_return('')
      end

      it 'levanta um StandardError informando que a transcrição está vazia' do
        expect { transcriber.transcribe(audio_file_path) }
          .to raise_error(StandardError, /transcrição de áudio retornou vazia/)
      end
    end

    context 'quando o serviço Whisper lança erro' do
      let(:wyoming_client_mock) { double('WyomingWhisperClient') }

      before do
        allow(WyomingWhisperClient).to receive(:new).and_return(wyoming_client_mock)
        allow(wyoming_client_mock).to receive(:transcribe).and_raise(StandardError, 'Erro na transcrição')
      end

      it 'propaga o erro' do
        expect { transcriber.transcribe(audio_file_path) }
          .to raise_error(StandardError, /Erro na transcrição/)
      end
    end
  end
end
