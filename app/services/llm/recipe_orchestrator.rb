require "json"

module Llm
  class RecipeOrchestrator
    DEFAULT_PROMPT_LANGUAGE = "en"
    PROMPT_KEYS = %w[cook_recipes_agent json_only never_invent].freeze

    def initialize(
      model: ENV.fetch("OLLAMA_TEXT_MODEL", "qwen3:1.7b"),
      provider: ENV.fetch("LLM_PROVIDER", "ollama"),
      prompt_language: ENV.fetch("PROMPT_LANGUAGE", DEFAULT_PROMPT_LANGUAGE)
    )
      @model = model
      @provider = provider.to_sym
      @prompt_language = prompt_language
    end

    def process(text)
      response = chat.ask(text.to_s)
      content = response.content.to_s.strip
      return { erro: "A IA não retornou conteúdo para esta solicitação." } if content.blank?

      parse_response(content)
    rescue RubyLLM::Error => e
      { erro: "Falha na chamada da IA: #{e.message}" }
    rescue StandardError => e
      { erro: "Erro ao processar solicitação: #{e.message}" }
    end

    private

    def chat
      @chat ||= RubyLLM.chat(model: @model, provider: @provider, assume_model_exists: true)
                       .with_instructions(system_instructions)
                       .with_tools(Tools::ReceitaTool, choice: :required, calls: 1)
    end

    def system_instructions
      PROMPT_KEYS.map do |key|
        PromptRepository.fetch(key, language: @prompt_language)
      end.join("\n\n")
    end

    def parse_response(content)
      parsed = JSON.parse(content)

      case parsed
      when Hash
        parsed.deep_symbolize_keys
      when Array
        parsed.map { |item| item.is_a?(Hash) ? item.deep_symbolize_keys : item }
      else
        { resposta: content }
      end
    rescue JSON::ParserError
      { resposta: content }
    end
  end
end
