require 'rails_helper'

RSpec.describe Receita, type: :model do
  describe 'Validações' do
    it 'é válido com atributos obrigatórios (nome, ingredientes, preparo)' do
      receita = FactoryBot.build(:receita)
      expect(receita).to be_valid
    end

    it 'é inválido sem nome' do
      receita = FactoryBot.build(:receita, nome: nil)
      expect(receita).not_to be_valid
      expect(receita.errors[:nome]).to include("can't be blank")
    end

    it 'é inválido sem ingredientes' do
      receita = FactoryBot.build(:receita, ingredientes: nil)
      expect(receita).not_to be_valid
      expect(receita.errors[:ingredientes]).to include("can't be blank")
    end

    it 'é inválido sem modo de preparo' do
      receita = FactoryBot.build(:receita, preparo: nil)
      expect(receita).not_to be_valid
      expect(receita.errors[:preparo]).to include("can't be blank")
    end
  end

  describe 'Busca por texto (RN2)' do
    it 'retorna receitas que correspondem exato ou parcialmente ao nome' do
      receita1 = FactoryBot.create(:receita, nome: 'Bolo de Cenoura', descricao: 'Com cobertura de chocolate')
      receita2 = FactoryBot.create(:receita, nome: 'Torta de Limão', descricao: 'Muito azedinha')

      resultado = Receita.pesquisar('Cenoura')
      expect(resultado).to include(receita1)
      expect(resultado).not_to include(receita2)
    end

    it 'retorna receitas que correspondem parcialmente à descrição' do
      receita = FactoryBot.create(:receita, nome: 'Torta de Limão', descricao: 'Muito azedinha e docinha')
      
      resultado = Receita.pesquisar('azedinha')
      expect(resultado).to include(receita)
    end
  end
end
