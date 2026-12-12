class PatchNotesController < ApplicationController
  def new
  end

  def show
  end

  def reset
    reset_session
    redirect_to new_patch_note_path, status: :see_other
  end
end
