require 'json'
module Tools
  class ReceitaTool < RubyLLM::Tool
    description 'Registers a new recipe or searches saved recipes in the database.'
    param :action, type: :string, desc: "Action to execute: 'registrar' or 'pesquisar'"
    param :nome, type: :string, desc: 'Recipe name', required: false
    param :descricao, type: :string, desc: 'Recipe description', required: false
    param :ingredientes, type: :array, desc: 'Ingredients list for recipe registration', required: false
    param :preparo, type: :string, desc: 'Preparation instructions', required: false
    param :termo, type: :string, desc: 'Search term for recipe lookup', required: false

    def execute(action:, nome: nil, descricao: nil, ingredientes: nil, preparo: nil, termo: nil)
      case action.to_s.downcase
      when 'registrar'
        self.class.registrar(
          nome: nome,
          descricao: descricao,
          ingredientes: ingredientes,
          preparo: preparo
        )
      when 'pesquisar'
        search_term = termo.presence || nome.presence || descricao.presence
        self.class.pesquisar(termo: search_term)
      else
        { erro: "Ação inválida '#{action}'. Use 'registrar' ou 'pesquisar'." }
      end
    end
    def self.registrar(nome:, descricao: nil, ingredientes:, preparo:)
      receita = Receita.create!(
        nome: nome,
        descricao: descricao,
        ingredientes: normalize_ingredientes(ingredientes),
        preparo: preparo
      )
      format_response(receita)
    rescue ActiveRecord::RecordInvalid => e
      { erro: "Falha ao registrar: #{e.record.errors.full_messages.join(', ')}" }
    end

    def self.pesquisar(termo:)
      receitas = Receita.pesquisar(termo)
      receitas.map { |receita| format_response(receita) }
    end

    def self.normalize_ingredientes(ingredientes)
      return ingredientes if ingredientes.is_a?(Hash) || ingredientes.is_a?(Array)
      return [] if ingredientes.nil?

      JSON.parse(ingredientes)
    rescue JSON::ParserError, TypeError
      ingredientes.to_s.split(',').map(&:strip).reject(&:blank?)
    end
    private_class_method :normalize_ingredientes

    def self.format_response(receita)
      {
        nome: receita.nome,
        descricao: receita.descricao,
        ingredientes: receita.ingredientes,
        preparo: receita.preparo
      }
    end
    private_class_method :format_response
  end
end
