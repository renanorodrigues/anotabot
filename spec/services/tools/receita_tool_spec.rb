require 'rails_helper'

RSpec.describe Tools::ReceitaTool do
  describe '#execute' do
    subject(:tool) { described_class.new }

    it 'executa ação de registro chamando a API da classe' do
      allow(described_class).to receive(:registrar).and_return({ nome: 'Crepioca' })

      resultado = tool.execute(
        action: 'registrar',
        nome: 'Crepioca',
        descricao: 'Ovo com tapioca',
        ingredientes: [{ nome: 'ovo' }],
        preparo: 'Bata e asse.'
      )

      expect(described_class).to have_received(:registrar)
      expect(resultado[:nome]).to eq('Crepioca')
    end

    it 'executa ação de pesquisa chamando a API da classe' do
      allow(described_class).to receive(:pesquisar).and_return([{ nome: 'Crepioca' }])

      resultado = tool.execute(action: 'pesquisar', termo: 'crepioca')

      expect(described_class).to have_received(:pesquisar).with(termo: 'crepioca')
      expect(resultado).to be_an(Array)
    end

    it 'retorna erro quando ação é inválida' do
      resultado = tool.execute(action: 'qualquer_coisa')

      expect(resultado[:erro]).to include('Ação inválida')
    end
  end
  describe '.registrar' do
    context 'com dados válidos' do
      it 'cria a receita no banco e retorna um hash estruturado' do
        resultado = described_class.registrar(
          nome: 'Crepioca',
          descricao: 'Ovo com tapioca',
          ingredientes: [{ nome: 'ovo', quantidade: 1 }, { nome: 'goma', quantidade: 2 }],
          preparo: 'Bata e asse.'
        )

        expect(Receita.count).to eq(1)
        expect(resultado).to be_a(Hash)
        expect(resultado[:nome]).to eq('Crepioca')
        expect(resultado[:descricao]).to eq('Ovo com tapioca')
      end
    end

    context 'com dados falhos' do
      it 'retorna um hash de erro quando falta nome' do
        resultado = described_class.registrar(
          nome: nil,
          descricao: 'Algo sem nome',
          ingredientes: [],
          preparo: 'Faz assim.'
        )

        expect(Receita.count).to eq(0)
        expect(resultado[:erro]).to be_present
      end
    end
  end

  describe '.pesquisar' do
    it 'retorna array de hashes correspondentes à pesquisa no banco' do
      Receita.create!(nome: 'Crepioca doce', descricao: 'Com chocolate', ingredientes: { 'item' => 'chocolate' }, preparo: 'Asse.')
      
      resultado = described_class.pesquisar(termo: 'doce')
      
      expect(resultado).to be_an(Array)
      expect(resultado.size).to eq(1)
      expect(resultado.first[:nome]).to eq('Crepioca doce')
    end

    it 'retorna um array vazio caso não ache' do
      resultado = described_class.pesquisar(termo: 'abobrinha')
      expect(resultado).to eq([])
    end
  end
end
