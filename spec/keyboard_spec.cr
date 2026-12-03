require "spec"
require "sdl3"
require "../src/key"
require "../src/keyboard"

private def register_keyboard_event(keyboard, code, down = true, repeated = false)
  raw = LibSdl3::Event.new
  raw.keyboard = LibSdl3::KeyboardEvent.new(
    type: down ? LibSdl3::EventType::KeyDown : LibSdl3::EventType::KeyUp,
    scancode: code,
    down: LibC::Char.new(down ? 1 : 0),
    repeat: LibC::Char.new(repeated ? 1 : 0),
  )
  keyboard.register(Sdl3::Event::Keyboard.new(raw))
end

describe PF::Keyboard do
  keyboard = PF::Keyboard.instance

  before_each do
    keyboard.keys.clear
    keyboard.keymap.clear
  end

  after_each do
    keyboard.keys.clear
    keyboard.keymap.clear
  end

  it "preserves unmapped physical key presses and releases" do
    key = keyboard[PF::Key::Code::A]
    register_keyboard_event(keyboard, PF::Key::Code::A)
    key.held?.should be_true
    key.pressed?.should be_true
    key.pressed?.should be_false
    keyboard.any_held?.should be_true

    register_keyboard_event(keyboard, PF::Key::Code::A, false)
    key.held?.should be_false
    key.released?.should be_true
    key.released?.should be_false
    keyboard.any_held?.should be_false
  end

  it "exposes mapped physical and action states independently" do
    keyboard.map(PF::Key::Code::A, "left")
    register_keyboard_event(keyboard, PF::Key::Code::A)

    keyboard["left"].held?.should be_true
    keyboard[PF::Key::Code::A].held?.should be_true
    keyboard["left"].pressed?.should be_true
    keyboard[PF::Key::Code::A].pressed?.should be_true
    keyboard["left"].pressed?.should be_false
    keyboard[PF::Key::Code::A].pressed?.should be_false

    register_keyboard_event(keyboard, PF::Key::Code::A, false)
    keyboard["left"].released?.should be_true
    keyboard[PF::Key::Code::A].released?.should be_true
    keyboard.any_held?.should be_false
  end

  { {PF::Key::Code::A, PF::Key::Code::Left}, {PF::Key::Code::Left, PF::Key::Code::A} }.each do |(first, second)|
    it "keeps the action held after releasing #{first} while #{second} remains down" do
      keyboard.map({PF::Key::Code::A => "left", PF::Key::Code::Left => "left"})
      register_keyboard_event(keyboard, first)
      register_keyboard_event(keyboard, second)
      register_keyboard_event(keyboard, first, false)

      keyboard["left"].held?.should be_true
      keyboard["left"].released?.should be_false
      keyboard[first].held?.should be_false
      keyboard[second].held?.should be_true
      keyboard.any_held?.should be_true

      register_keyboard_event(keyboard, second, false)
      keyboard["left"].held?.should be_false
      keyboard["left"].released?.should be_true
      keyboard["left"].released?.should be_false
      keyboard.any_held?.should be_false
    end
  end

  it "does not report another action press when a second alias is pressed" do
    keyboard.map({PF::Key::Code::A => "left", PF::Key::Code::Left => "left"})
    register_keyboard_event(keyboard, PF::Key::Code::A)
    keyboard["left"].pressed?.should be_true

    register_keyboard_event(keyboard, PF::Key::Code::Left)
    keyboard["left"].pressed?.should be_false
    keyboard["left"].released?.should be_false
  end

  it "ignores releases of an alias that was not pressed" do
    keyboard.map({PF::Key::Code::A => "left", PF::Key::Code::Left => "left"})
    register_keyboard_event(keyboard, PF::Key::Code::A)
    keyboard["left"].pressed?.should be_true

    register_keyboard_event(keyboard, PF::Key::Code::Left, false)
    keyboard["left"].held?.should be_true
    keyboard["left"].pressed?.should be_false
    keyboard["left"].released?.should be_false
  end

  it "does not rearm an action until every held alias has been released" do
    keyboard.map({PF::Key::Code::A => "left", PF::Key::Code::Left => "left"})
    register_keyboard_event(keyboard, PF::Key::Code::A)
    keyboard["left"].pressed?.should be_true
    register_keyboard_event(keyboard, PF::Key::Code::Left)
    register_keyboard_event(keyboard, PF::Key::Code::Left, false)
    register_keyboard_event(keyboard, PF::Key::Code::Left)
    keyboard["left"].held?.should be_true
    keyboard["left"].pressed?.should be_false

    register_keyboard_event(keyboard, PF::Key::Code::A, false)
    register_keyboard_event(keyboard, PF::Key::Code::Left, false)
    keyboard["left"].released?.should be_true
    register_keyboard_event(keyboard, PF::Key::Code::A)
    keyboard["left"].pressed?.should be_true
    keyboard["left"].pressed?.should be_false
  end

  it "propagates mapped repeat events without creating another press" do
    keyboard.map(PF::Key::Code::A, "left")
    register_keyboard_event(keyboard, PF::Key::Code::A)
    keyboard["left"].pressed?.should be_true
    keyboard[PF::Key::Code::A].pressed?.should be_true

    register_keyboard_event(keyboard, PF::Key::Code::A, repeated: true)
    keyboard["left"].held?.should be_true
    keyboard["left"].pressed?.should be_false
    keyboard["left"].repeat?.should be_true
    keyboard["left"].repeat?.should be_false
    keyboard[PF::Key::Code::A].pressed?.should be_false
    keyboard[PF::Key::Code::A].repeat?.should be_true
    keyboard[PF::Key::Code::A].repeat?.should be_false
  end

  it "preserves unmapped repeat events" do
    register_keyboard_event(keyboard, PF::Key::Code::A)
    keyboard[PF::Key::Code::A].pressed?.should be_true
    register_keyboard_event(keyboard, PF::Key::Code::A, repeated: true)
    keyboard[PF::Key::Code::A].held?.should be_true
    keyboard[PF::Key::Code::A].pressed?.should be_false
    keyboard[PF::Key::Code::A].repeat?.should be_true
    keyboard[PF::Key::Code::A].repeat?.should be_false
  end

  it "keeps different mapped actions independent" do
    keyboard.map({PF::Key::Code::A => "left", PF::Key::Code::Left => "left", PF::Key::Code::D => "right"})
    register_keyboard_event(keyboard, PF::Key::Code::A)
    register_keyboard_event(keyboard, PF::Key::Code::Left)
    register_keyboard_event(keyboard, PF::Key::Code::D)
    register_keyboard_event(keyboard, PF::Key::Code::A, false)
    keyboard["left"].held?.should be_true
    keyboard["right"].held?.should be_true

    register_keyboard_event(keyboard, PF::Key::Code::Left, false)
    keyboard["left"].held?.should be_false
    keyboard["right"].held?.should be_true
    register_keyboard_event(keyboard, PF::Key::Code::D, false)
    keyboard.any_held?.should be_false
  end
end
