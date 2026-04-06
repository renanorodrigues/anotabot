require 'yaml'

class PromptRepository
  BASE_PATH = Rails.root.join('config/prompts')
  DEFAULT_LANGUAGE = 'en'

  class PromptNotFoundError < StandardError; end

  def self.fetch(name, language: ENV.fetch('PROMPT_LANGUAGE', DEFAULT_LANGUAGE))
    prompt_name = name.to_s.strip
    raise ArgumentError, 'Prompt name is required.' if prompt_name.blank?

    file_path = resolve_file(prompt_name, language)
    payload = YAML.safe_load(File.read(file_path), aliases: false) || {}
    prompt = payload['prompt'].to_s.strip
    raise PromptNotFoundError, "Prompt '#{prompt_name}' está vazio em #{file_path}." if prompt.blank?

    prompt
  end

  def self.resolve_file(name, language)
    normalized_language = normalize_language(language)
    preferred = BASE_PATH.join("#{name}_#{normalized_language}.yml")
    fallback = BASE_PATH.join("#{name}.yml")

    return preferred if normalized_language.present? && preferred.exist?
    return fallback if fallback.exist?

    raise PromptNotFoundError, "Prompt '#{name}' não encontrado para o idioma '#{language}'."
  end
  private_class_method :resolve_file

  def self.normalize_language(language)
    value = language.to_s.downcase
    return 'en' if value.start_with?('en')
    return 'pt' if value.start_with?('pt')

    value.gsub(/[^a-z]/, '')
  end
  private_class_method :normalize_language
end
