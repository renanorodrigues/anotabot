class CreateReceitas < ActiveRecord::Migration[8.0]
  def change
    create_table :receitas do |t|
      t.string :nome
      t.string :descricao
      t.jsonb :ingredientes
      t.string :preparo

      t.timestamps
    end
  end
end
