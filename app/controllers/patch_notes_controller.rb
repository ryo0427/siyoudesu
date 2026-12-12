class PatchNotesController < ApplicationController
  def new
    @event_input = EventInput.new(content: session[:event_content])
  end

  def create
    @event_input = EventInput.new(event_input_params)

    if @event_input.valid?
      session[:event_content] = @event_input.content
      redirect_to result_path, status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def show
  end

  def reset
    reset_session
    redirect_to new_patch_note_path, status: :see_other
  end

  private

  def event_input_params
    params.expect(event_input: [ :content ])
  end
end
