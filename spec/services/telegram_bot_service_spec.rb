require 'rails_helper'
require 'telegram/bot'
require 'stringio'

RSpec.describe TelegramBotService do
  let(:bot_mock) { double('TelegramBot') }
  let(:api_mock) { double('TelegramAPI') }
  let(:chat_mock) { double('Chat', id: 123) }

  before do
    allow(bot_mock).to receive(:api).and_return(api_mock)
    allow(api_mock).to receive(:send_message)
    Rails.cache.clear
  end

  describe '.process_message' do
    context 'quando a mensagem é texto' do
      let(:message) { double('Message', text: 'pesquisar bolo', voice: nil, audio: nil, chat: chat_mock) }

      it 'consulta a IA (MOCKcado) via texto e envia a reposta' do
        orchestrator_mock = double('RecipeOrchestrator')
        allow(orchestrator_mock).to receive(:process).and_return([ { nome: 'Bolo Doce', descricao: 'Bolo legal' } ])
        allow(Llm::RecipeOrchestrator).to receive(:new).and_return(orchestrator_mock)

        described_class.process_message(bot_mock, message)

        expect(api_mock).to have_received(:send_message).with(hash_including(text: /Bolo Doce/))
      end

      it 'grava o resultado no cache do redis por 24h e impede rechamadas', :time_travel do
        orchestrator_mock = double('RecipeOrchestrator')
        allow(orchestrator_mock).to receive(:process).and_return("Resposta cacheada")
        allow(Llm::RecipeOrchestrator).to receive(:new).and_return(orchestrator_mock)

        # Primeiro mock do cache que simula miss e grava a resposta
        expect(Rails.cache).to receive(:fetch).with(/receita_query_/, expires_in: 24.hours).and_yield
        described_class.process_message(bot_mock, message)
      end
    end

    context 'quando a mensagem é áudio (voice)' do
      let(:voice_mock) { double('Voice', file_id: 'voice_file_123') }
      let(:file_info_mock) { double('FileInfo', file_path: 'audio/sample.ogg') }
      let(:message) { double('Message', text: nil, voice: voice_mock, audio: nil, chat: chat_mock) }

      it 'transcreve o áudio e processa o texto transcrito' do
        allow(api_mock).to receive(:get_file).and_return(file_info_mock)

        # Mock do download do arquivo
        allow(URI).to receive(:open).and_yield(StringIO.new('fake-audio-data'))

        # Mock do transcritor
        transcriber_mock = double('AudioTranscriber')
        allow(transcriber_mock).to receive(:transcribe).and_return('Quero registrar uma receita de bolo')
        allow(Llm::AudioTranscriber).to receive(:new).and_return(transcriber_mock)

        # Mock do orchestrator
        orchestrator_mock = double('RecipeOrchestrator')
        allow(orchestrator_mock).to receive(:process).and_return({ nome: 'Bolo', descricao: 'Bolo delicioso' })
        allow(Llm::RecipeOrchestrator).to receive(:new).and_return(orchestrator_mock)

        described_class.process_message(bot_mock, message)

        expect(transcriber_mock).to have_received(:transcribe)
        expect(orchestrator_mock).to have_received(:process).with('Quero registrar uma receita de bolo')
        expect(api_mock).to have_received(:send_message).with(hash_including(text: /Bolo/))
      end
    end

    context 'quando a mensagem é áudio (audio file)' do
      let(:audio_mock) { double('Audio', file_id: 'audio_file_456') }
      let(:file_info_mock) { double('FileInfo', file_path: 'audio/music.mp3') }
      let(:message) { double('Message', text: nil, voice: nil, audio: audio_mock, chat: chat_mock) }

      it 'transcreve o áudio e processa o texto transcrito' do
        allow(api_mock).to receive(:get_file).and_return(file_info_mock)

        # Mock do download do arquivo
        allow(URI).to receive(:open).and_yield(StringIO.new('fake-audio-data'))

        # Mock do transcritor
        transcriber_mock = double('AudioTranscriber')
        allow(transcriber_mock).to receive(:transcribe).and_return('Pesquisar receita de torta')
        allow(Llm::AudioTranscriber).to receive(:new).and_return(transcriber_mock)

        # Mock do orchestrator
        orchestrator_mock = double('RecipeOrchestrator')
        allow(orchestrator_mock).to receive(:process).and_return({ resposta: 'Encontrei a receita de torta' })
        allow(Llm::RecipeOrchestrator).to receive(:new).and_return(orchestrator_mock)

        described_class.process_message(bot_mock, message)

        expect(transcriber_mock).to have_received(:transcribe)
        expect(orchestrator_mock).to have_received(:process).with('Pesquisar receita de torta')
        expect(api_mock).to have_received(:send_message).with(hash_including(text: /Encontrei a receita de torta/))
      end
    end

    context 'quando a mensagem é formato não suportado' do
      let(:message) { double('Message', text: nil, voice: nil, audio: nil, chat: chat_mock) }

      it 'responde que só aceita texto ou áudio (RN4)' do
        described_class.process_message(bot_mock, message)
        expect(api_mock).to have_received(:send_message).with(hash_including(text: /texto ou arquivo de áudio/))
      end
    end

    context 'quando ocorre erro na transcrição de áudio' do
      let(:voice_mock) { double('Voice', file_id: 'voice_file_789') }
      let(:file_info_mock) { double('FileInfo', file_path: 'audio/test.ogg') }
      let(:message) { double('Message', text: nil, voice: voice_mock, audio: nil, chat: chat_mock) }

      it 'envia mensagem de erro ao usuário' do
        allow(api_mock).to receive(:get_file).and_return(file_info_mock)
        allow(URI).to receive(:open).and_raise(StandardError, 'Erro no download')

        described_class.process_message(bot_mock, message)

        expect(api_mock).to have_received(:send_message).with(hash_including(text: /Não foi possível processar/))
      end
    end
  end
end
