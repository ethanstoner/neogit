# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Revert Popup", :git, :nvim, :popup do
  let(:keymap) { "v" }

  let(:view) do
    [
      "Arguments                                                                       ",
      "=m Replay merge relative to parent (--mainline=)                                ",
      "-e Edit commit messages (--edit)                                                ",
      "-E Don't edit commit messages (--no-edit)                                       ",
      "-s Add Signed-off-by lines (--signoff)                                          ",
      "=s Strategy (--strategy=)                                                       ",
      "-S Sign using gpg (--gpg-sign=)                                                 ",
      "                                                                                ",
      "Revert                                                                          ",
      "v Commit(s)                                                                     ",
      "V Changes                                                                       "
    ]
  end

  %w[v V].each { it_behaves_like "interaction", it }
  %w[=m -e -E -s =s -S].each { it_behaves_like "argument", it }

  describe "Actions" do
    describe "Revert Changes" do
      before do
        File.write("new_file.txt", "content to revert")
        git.add("new_file.txt")
        git.commit("add new_file")
        nvim.refresh
      end

      it "reverts a commit's changes without opening an editor" do
        nvim.keys("-E") # --no-edit: skip commit message editor
        nvim.keys("V")  # Revert Changes action
        nvim.keys("master<cr>") # master points to HEAD (add new_file commit)
        expect(File.exist?("new_file.txt")).to be false
      end
    end

    describe "Reverting a merge that changed nothing" do
      before do
        `git checkout --quiet -b side`
        File.write("new_file.txt", "same content")
        git.add("new_file.txt")
        git.commit("add new_file on side")

        `git checkout --quiet master`
        File.write("new_file.txt", "same content")
        git.add("new_file.txt")
        git.commit("add new_file on master")

        `git merge --quiet --no-ff side -m "merge side"`
        nvim.refresh
      end

      %w[v V].each do |action|
        it "does not leave a revert in progress with '#{action}'" do
          nvim.keys("=m1<cr>")
          nvim.keys("-E")
          nvim.keys(action)
          nvim.keys("master<cr>")

          await { expect(nvim.cmd("messages").join).to include("Nothing to commit") }
          expect(File.exist?(".git/REVERT_HEAD")).to be false
          expect(git.log(1).execute.first.message).to eq("merge side")
        end
      end
    end
  end
end
