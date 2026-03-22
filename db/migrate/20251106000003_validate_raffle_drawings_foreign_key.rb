class ValidateRaffleDrawingsForeignKey < ActiveRecord::Migration[8.0]
  def change
    validate_foreign_key :raffle_tickets, :raffle_drawings
  end
end
