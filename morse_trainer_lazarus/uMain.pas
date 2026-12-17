unit uMain;

{ Main form for the Morse Code Trainer. All controls are created in code
  (no .lfm resource needed), so this unit is self-contained: drop it plus
  uMorseSound.pas and MorseTrainer.lpr into a Lazarus project and it just
  works. See the five tabs: Copy Practice, Koch Trainer, Send/Playback,
  Random Text, and Settings. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Math, Forms, Controls, StdCtrls, ComCtrls, Spin, Dialogs,
  IniFiles, uMorseSound, uLocale;

type

  { TForm1 }

  TForm1 = class(TForm)
  private
    Settings: TTrainerSettings;
    KochLevel: Integer;

    PageControl1: TPageControl;
    tsCopy, tsKoch, tsSend, tsRandom, tsSettings: TTabSheet;

    // Copy Practice tab
    lblCopyInstructions, lblCopyYourAnswer, lblCopyScore: TLabel;
    edtCopyAnswer: TEdit;
    btnCopyStart, btnCopyStop: TButton;
    memCopyLog: TMemo;
    CopyRunning: Boolean;
    CopyTarget: Char;
    CopyTotal, CopyCorrect: Integer;

    // Koch Trainer tab
    lblKochInstructions, lblKochYourAnswer, lblKochScore, lblKochChars: TLabel;
    edtKochAnswer: TEdit;
    btnKochStart, btnKochStop: TButton;
    memKochLog: TMemo;
    KochRunning: Boolean;
    KochTarget: Char;
    KochTotal, KochCorrect, KochRoundSize: Integer;

    // Send / Playback tab
    lblSendInstructions, lblMorsePatternLabel: TLabel;
    edtSendText: TEdit;
    btnSendPlay: TButton;
    memSendPattern: TMemo;

    // Random Text tab
    lblRandomInstructions: TLabel;
    rbLetters, rbNumbers, rbFileText: TRadioButton;
    btnBrowseFile: TButton;
    lblFileInfo: TLabel;
    OpenDialog1: TOpenDialog;
    cbTargetRate: TCheckBox;
    speTargetCPM: TSpinEdit;
    lblCpmUnit: TLabel;
    btnRandomPlay, btnRandomStop, btnContext: TButton;
    lblRandomProgress, lblRandomRate: TLabel;
    memRandomText: TMemo;
    LoadedFileText, LoadedFileName: String;
    RandomFullText: String;
    RandomRunning, RandomStopRequested: Boolean;
    // Actual throughput of the last generated/loaded Random Text run,
    // measured from the real generated audio rather than assumed from the
    // WPM setting -- see UpdateRandomRateLabel for why these can differ.
    LastRandomCPM, LastRandomWPM: Double;
    HasRandomRate: Boolean;

    // Settings tab
    lblCharSpeed, lblEffectiveSpeed, lblToneFreq, lblFarnsworthExplain, lblLanguage: TLabel;
    speWPM, speFarnsworth, speFreq: TSpinEdit;
    cbUseFarnsworth: TCheckBox;
    cboLanguage: TComboBox;

    procedure BuildCopyTab;
    procedure BuildKochTab;
    procedure BuildSendTab;
    procedure BuildSettingsTab;
    procedure ApplyLocale;

    procedure UpdateCopyScoreLabel;
    procedure UpdateKochScoreLabel;

    procedure CopyStartClick(Sender: TObject);
    procedure CopyStopClick(Sender: TObject);
    procedure CopyAnswerKeyPress(Sender: TObject; var Key: Char);
    procedure CopyPlayNext;

    procedure KochStartClick(Sender: TObject);
    procedure KochStopClick(Sender: TObject);
    procedure KochAnswerKeyPress(Sender: TObject; var Key: Char);
    procedure KochPlayNext;
    procedure FinishKochRound;

    procedure SendPlayClick(Sender: TObject);

    procedure BuildRandomTab;
    procedure RandomModeClick(Sender: TObject);
    procedure BrowseFileClick(Sender: TObject);
    procedure RandomPlayClick(Sender: TObject);
    procedure RandomStopClick(Sender: TObject);
    procedure TargetRateClick(Sender: TObject);
    procedure ContextClick(Sender: TObject);
    procedure UpdateRandomRateLabel(const PlaySettings: TTrainerSettings);
    procedure RefreshRandomRateLabel;

    procedure SettingsChanged(Sender: TObject);
    procedure LanguageChanged(Sender: TObject);

    procedure LoadSettingsFromIni;
    procedure SaveSettingsToIni;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  Form1: TForm1;

implementation

{ TForm1 }

constructor TForm1.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Randomize;

  Caption := 'Morse Code Trainer';
  Width := 620;
  Height := 600;
  Position := poScreenCenter;

  Settings.WPM := 20;
  Settings.FarnsworthWPM := 20;
  Settings.Freq := 700.0;
  KochLevel := 2;
  KochRoundSize := 20;

  PageControl1 := TPageControl.Create(Self);
  PageControl1.Parent := Self;
  PageControl1.Align := alClient;

  tsCopy := PageControl1.AddTabSheet;
  tsCopy.Caption := 'Copy Practice';
  tsKoch := PageControl1.AddTabSheet;
  tsKoch.Caption := 'Koch Trainer';
  tsSend := PageControl1.AddTabSheet;
  tsSend.Caption := 'Send / Playback';
  tsRandom := PageControl1.AddTabSheet;
  tsRandom.Caption := 'Random Text';
  tsSettings := PageControl1.AddTabSheet;
  tsSettings.Caption := 'Settings';

  BuildCopyTab;
  BuildKochTab;
  BuildSendTab;
  BuildRandomTab;
  BuildSettingsTab;

  // Re-applies every translated caption in the current language (detected
  // from the Windows UI language, or whatever the Settings-tab dropdown
  // was last set to). The Build*Tab calls above still set plain-English
  // captions first -- that's harmless, ApplyLocale immediately overwrites
  // them, and it keeps each tab's construction code readable on its own.
  ApplyLocale;

  // Overrides the defaults above with whatever was saved last time (if
  // anything was). Safe to call even on first run: when the ini file
  // doesn't exist yet, every ReadXxx below just returns the default we
  // pass it, so this is a no-op.
  LoadSettingsFromIni;
end;

destructor TForm1.Destroy;
begin
  SaveSettingsToIni;
  inherited Destroy;
end;

// Keeps the saved settings next to the compiled exe, so the app stays a
// single portable folder -- no registry, no per-user AppData entry to
// hunt down if you want to reset it or carry settings to another PC.
function SettingsFileName: String;
begin
  Result := ChangeFileExt(Application.ExeName, '.ini');
end;

procedure TForm1.LoadSettingsFromIni;
var
  Ini: TIniFile;
  LangIndex: Integer;
begin
  try
    Ini := TIniFile.Create(SettingsFileName);
    try
      speWPM.Value := Ini.ReadInteger('Settings', 'WPM', speWPM.Value);
      cbUseFarnsworth.Checked := Ini.ReadBool('Settings', 'UseFarnsworth', cbUseFarnsworth.Checked);
      speFarnsworth.Value := Ini.ReadInteger('Settings', 'FarnsworthWPM', speFarnsworth.Value);
      speFreq.Value := Ini.ReadInteger('Settings', 'ToneFreqHz', speFreq.Value);
      LangIndex := Ini.ReadInteger('Settings', 'Language', Ord(CurrentLang));
      if (LangIndex >= 0) and (LangIndex < LanguageCount) then
        CurrentLang := TAppLanguage(LangIndex);
    finally
      Ini.Free;
    end;
  except
    // Missing/unreadable ini: just carry on with whatever the tabs were
    // already built with -- never block startup over this.
  end;

  // Re-derives Settings.* and the Farnsworth enabled/clamped state from
  // whatever was just loaded (same normalization every spinedit/checkbox
  // change goes through), then refreshes the dropdown and every caption to
  // match the loaded language.
  SettingsChanged(nil);
  if (cboLanguage <> nil) and (cboLanguage.ItemIndex <> Ord(CurrentLang)) then
    cboLanguage.ItemIndex := Ord(CurrentLang);
  ApplyLocale;
end;

procedure TForm1.SaveSettingsToIni;
var
  Ini: TIniFile;
begin
  try
    Ini := TIniFile.Create(SettingsFileName);
    try
      Ini.WriteInteger('Settings', 'WPM', speWPM.Value);
      Ini.WriteBool('Settings', 'UseFarnsworth', cbUseFarnsworth.Checked);
      Ini.WriteInteger('Settings', 'FarnsworthWPM', speFarnsworth.Value);
      Ini.WriteInteger('Settings', 'ToneFreqHz', speFreq.Value);
      Ini.WriteInteger('Settings', 'Language', Ord(CurrentLang));
    finally
      Ini.Free;
    end;
  except
    // Best-effort: if the exe's folder isn't writable (e.g. installed under
    // Program Files without elevation), just skip saving rather than throw
    // on application close.
  end;
end;

{ ------------------------------------------------------------------ }
{ Copy Practice tab                                                   }
{ ------------------------------------------------------------------ }

procedure TForm1.BuildCopyTab;
begin
  lblCopyInstructions := TLabel.Create(Self);
  lblCopyInstructions.Parent := tsCopy;
  lblCopyInstructions.Left := 16; lblCopyInstructions.Top := 16;
  lblCopyInstructions.Caption := 'Click Start, then type the character you hear and press Enter.';
  // AutoSize defaults to True, which makes a TLabel ignore WordWrap/Width
  // entirely and render its whole Caption as one line -- fine for English,
  // but several translations of this run long enough to run off the edge
  // of the form. Turning AutoSize off is what makes WordWrap/Width actually
  // take effect, for every instructional label on every tab below.
  lblCopyInstructions.AutoSize := False;
  lblCopyInstructions.WordWrap := True;
  lblCopyInstructions.Width := 560; lblCopyInstructions.Height := 36;

  btnCopyStart := TButton.Create(Self);
  btnCopyStart.Parent := tsCopy;
  btnCopyStart.Left := 16; btnCopyStart.Top := 60; btnCopyStart.Width := 90;
  btnCopyStart.Caption := 'Start';
  btnCopyStart.OnClick := @CopyStartClick;

  btnCopyStop := TButton.Create(Self);
  btnCopyStop.Parent := tsCopy;
  btnCopyStop.Left := 112; btnCopyStop.Top := 60; btnCopyStop.Width := 90;
  btnCopyStop.Caption := 'Stop';
  btnCopyStop.Enabled := False;
  btnCopyStop.OnClick := @CopyStopClick;

  lblCopyYourAnswer := TLabel.Create(Self);
  lblCopyYourAnswer.Parent := tsCopy;
  lblCopyYourAnswer.Left := 16; lblCopyYourAnswer.Top := 104;
  lblCopyYourAnswer.Caption := 'Your answer:';

  edtCopyAnswer := TEdit.Create(Self);
  edtCopyAnswer.Parent := tsCopy;
  edtCopyAnswer.Left := 100; edtCopyAnswer.Top := 100; edtCopyAnswer.Width := 50;
  edtCopyAnswer.MaxLength := 1;
  edtCopyAnswer.Enabled := False;
  edtCopyAnswer.OnKeyPress := @CopyAnswerKeyPress;

  lblCopyScore := TLabel.Create(Self);
  lblCopyScore.Parent := tsCopy;
  lblCopyScore.Left := 16; lblCopyScore.Top := 136;
  lblCopyScore.Caption := 'Score: 0/0 (0.0%)';

  memCopyLog := TMemo.Create(Self);
  memCopyLog.Parent := tsCopy;
  memCopyLog.Left := 16; memCopyLog.Top := 168;
  memCopyLog.Width := 560; memCopyLog.Height := 240;
  memCopyLog.ReadOnly := True;
  memCopyLog.ScrollBars := ssVertical;
  memCopyLog.Anchors := [akLeft, akTop, akRight, akBottom];
end;

procedure TForm1.UpdateCopyScoreLabel;
var
  Pct: Double;
begin
  if CopyTotal > 0 then Pct := 100.0 * CopyCorrect / CopyTotal else Pct := 0.0;
  lblCopyScore.Caption := Format(T(sScoreFmt), [CopyCorrect, CopyTotal, Pct]);
end;

procedure TForm1.CopyStartClick(Sender: TObject);
begin
  CopyRunning := True;
  CopyTotal := 0;
  CopyCorrect := 0;
  memCopyLog.Clear;
  UpdateCopyScoreLabel;
  btnCopyStart.Enabled := False;
  btnCopyStop.Enabled := True;
  edtCopyAnswer.Enabled := True;
  edtCopyAnswer.SetFocus;
  CopyPlayNext;
end;

procedure TForm1.CopyStopClick(Sender: TObject);
begin
  CopyRunning := False;
  btnCopyStart.Enabled := True;
  btnCopyStop.Enabled := False;
  edtCopyAnswer.Enabled := False;
  memCopyLog.Lines.Add(T(sCopySessionStopped));
end;

procedure TForm1.CopyPlayNext;
const
  CharsetStr = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
begin
  CopyTarget := CharsetStr[1 + Random(Length(CharsetStr))];
  edtCopyAnswer.Text := '';
  PlayText(CopyTarget, Settings);
end;

procedure TForm1.CopyAnswerKeyPress(Sender: TObject; var Key: Char);
var
  Guess: Char;
begin
  if not CopyRunning then Exit;
  if Key <> #13 then Exit;
  Key := #0;
  if edtCopyAnswer.Text = '' then Exit;

  Guess := UpCase(edtCopyAnswer.Text[1]);
  Inc(CopyTotal);
  if Guess = CopyTarget then
  begin
    Inc(CopyCorrect);
    memCopyLog.Lines.Add(Format(T(sCopyCorrectFmt), [Guess]));
  end
  else
    memCopyLog.Lines.Add(Format(T(sCopyWrongFmt), [Guess, CopyTarget]));

  UpdateCopyScoreLabel;
  CopyPlayNext;
end;

{ ------------------------------------------------------------------ }
{ Koch Trainer tab                                                    }
{ ------------------------------------------------------------------ }

procedure TForm1.BuildKochTab;
begin
  lblKochInstructions := TLabel.Create(Self);
  lblKochInstructions.Parent := tsKoch;
  lblKochInstructions.Left := 16; lblKochInstructions.Top := 16;
  lblKochInstructions.Caption := 'Adaptive trainer: clear a 20-character round at >=90% to unlock the next character.';
  lblKochInstructions.AutoSize := False;
  lblKochInstructions.WordWrap := True;
  lblKochInstructions.Width := 560; lblKochInstructions.Height := 36;

  lblKochChars := TLabel.Create(Self);
  lblKochChars.Parent := tsKoch;
  lblKochChars.Left := 16; lblKochChars.Top := 56;
  lblKochChars.Caption := 'Characters: ' + Copy(KochOrder, 1, KochLevel);

  btnKochStart := TButton.Create(Self);
  btnKochStart.Parent := tsKoch;
  btnKochStart.Left := 16; btnKochStart.Top := 88; btnKochStart.Width := 90;
  btnKochStart.Caption := 'Start Round';
  btnKochStart.OnClick := @KochStartClick;

  btnKochStop := TButton.Create(Self);
  btnKochStop.Parent := tsKoch;
  btnKochStop.Left := 112; btnKochStop.Top := 88; btnKochStop.Width := 90;
  btnKochStop.Caption := 'Stop';
  btnKochStop.Enabled := False;
  btnKochStop.OnClick := @KochStopClick;

  lblKochYourAnswer := TLabel.Create(Self);
  lblKochYourAnswer.Parent := tsKoch;
  lblKochYourAnswer.Left := 16; lblKochYourAnswer.Top := 132;
  lblKochYourAnswer.Caption := 'Your answer:';

  edtKochAnswer := TEdit.Create(Self);
  edtKochAnswer.Parent := tsKoch;
  edtKochAnswer.Left := 100; edtKochAnswer.Top := 128; edtKochAnswer.Width := 50;
  edtKochAnswer.MaxLength := 1;
  edtKochAnswer.Enabled := False;
  edtKochAnswer.OnKeyPress := @KochAnswerKeyPress;

  lblKochScore := TLabel.Create(Self);
  lblKochScore.Parent := tsKoch;
  lblKochScore.Left := 16; lblKochScore.Top := 164;
  lblKochScore.Caption := 'Score: 0/0 (0.0%)';

  memKochLog := TMemo.Create(Self);
  memKochLog.Parent := tsKoch;
  memKochLog.Left := 16; memKochLog.Top := 196;
  memKochLog.Width := 560; memKochLog.Height := 220;
  memKochLog.ReadOnly := True;
  memKochLog.ScrollBars := ssVertical;
  memKochLog.Anchors := [akLeft, akTop, akRight, akBottom];
end;

procedure TForm1.UpdateKochScoreLabel;
var
  Pct: Double;
begin
  if KochTotal > 0 then Pct := 100.0 * KochCorrect / KochTotal else Pct := 0.0;
  lblKochScore.Caption := Format(T(sScoreFmt), [KochCorrect, KochTotal, Pct]);
end;

procedure TForm1.KochStartClick(Sender: TObject);
begin
  KochRunning := True;
  KochTotal := 0;
  KochCorrect := 0;
  memKochLog.Clear;
  UpdateKochScoreLabel;
  btnKochStart.Enabled := False;
  btnKochStop.Enabled := True;
  edtKochAnswer.Enabled := True;
  edtKochAnswer.SetFocus;
  KochPlayNext;
end;

procedure TForm1.KochStopClick(Sender: TObject);
begin
  KochRunning := False;
  btnKochStart.Enabled := True;
  btnKochStop.Enabled := False;
  edtKochAnswer.Enabled := False;
  memKochLog.Lines.Add(T(sKochRoundStoppedEarly));
end;

procedure TForm1.KochPlayNext;
begin
  if KochTotal >= KochRoundSize then
  begin
    FinishKochRound;
    Exit;
  end;
  KochTarget := KochOrder[1 + Random(KochLevel)];
  edtKochAnswer.Text := '';
  PlayText(KochTarget, Settings);
end;

procedure TForm1.KochAnswerKeyPress(Sender: TObject; var Key: Char);
var
  Guess: Char;
begin
  if not KochRunning then Exit;
  if Key <> #13 then Exit;
  Key := #0;
  if edtKochAnswer.Text = '' then Exit;

  Guess := UpCase(edtKochAnswer.Text[1]);
  Inc(KochTotal);
  if Guess = KochTarget then
  begin
    Inc(KochCorrect);
    memKochLog.Lines.Add(Format(T(sKochCorrectFmt), [KochTotal, KochRoundSize, Guess]));
  end
  else
    memKochLog.Lines.Add(Format(T(sKochWrongFmt), [KochTotal, KochRoundSize, Guess, KochTarget]));

  UpdateKochScoreLabel;
  KochPlayNext;
end;

procedure TForm1.FinishKochRound;
var
  Pct: Double;
begin
  KochRunning := False;
  btnKochStart.Enabled := True;
  btnKochStop.Enabled := False;
  edtKochAnswer.Enabled := False;

  if KochTotal > 0 then Pct := 100.0 * KochCorrect / KochTotal else Pct := 0.0;
  memKochLog.Lines.Add(Format(T(sKochRoundCompleteFmt), [KochCorrect, KochTotal, Pct]));

  if (Pct >= 90.0) and (KochLevel < KochMaxLevel) then
  begin
    Inc(KochLevel);
    memKochLog.Lines.Add(Format(T(sKochLevelUpFmt),
      [KochLevel, Copy(KochOrder, 1, KochLevel)]));
    lblKochChars.Caption := Format(T(sKochCharactersFmt), [Copy(KochOrder, 1, KochLevel)]);
  end
  else if KochLevel >= KochMaxLevel then
    memKochLog.Lines.Add(T(sKochFullUnlocked))
  else
    memKochLog.Lines.Add(Format(T(sKochKeepPracticingFmt), [Copy(KochOrder, 1, KochLevel)]));
end;

{ ------------------------------------------------------------------ }
{ Send / Playback Practice tab                                        }
{ ------------------------------------------------------------------ }

procedure TForm1.BuildSendTab;
begin
  lblSendInstructions := TLabel.Create(Self);
  lblSendInstructions.Parent := tsSend;
  lblSendInstructions.Left := 16; lblSendInstructions.Top := 16;
  lblSendInstructions.Caption := 'Type text below and click Play to hear it in Morse.';
  lblSendInstructions.AutoSize := False;
  lblSendInstructions.WordWrap := True;
  lblSendInstructions.Width := 560; lblSendInstructions.Height := 36;

  edtSendText := TEdit.Create(Self);
  edtSendText.Parent := tsSend;
  edtSendText.Left := 16; edtSendText.Top := 60; edtSendText.Width := 440;

  btnSendPlay := TButton.Create(Self);
  btnSendPlay.Parent := tsSend;
  btnSendPlay.Left := 464; btnSendPlay.Top := 58; btnSendPlay.Width := 90;
  btnSendPlay.Caption := 'Play';
  btnSendPlay.OnClick := @SendPlayClick;

  lblMorsePatternLabel := TLabel.Create(Self);
  lblMorsePatternLabel.Parent := tsSend;
  lblMorsePatternLabel.Left := 16; lblMorsePatternLabel.Top := 96;
  lblMorsePatternLabel.Caption := 'Morse pattern:';

  memSendPattern := TMemo.Create(Self);
  memSendPattern.Parent := tsSend;
  memSendPattern.Left := 16; memSendPattern.Top := 120;
  memSendPattern.Width := 560; memSendPattern.Height := 280;
  memSendPattern.ReadOnly := True;
  memSendPattern.ScrollBars := ssVertical;
  memSendPattern.WordWrap := True;
  memSendPattern.Anchors := [akLeft, akTop, akRight, akBottom];
end;

procedure TForm1.SendPlayClick(Sender: TObject);
var
  Txt, PatternStr, Code: String;
  i, Consumed: Integer;
begin
  Txt := edtSendText.Text;
  if Txt = '' then Exit;

  // Uses MorseForAt (not a plain per-byte MorseFor loop) so a UTF-8
  // umlaut -- 2 bytes in Txt -- is read as one character here too,
  // matching what BuildMorseAudio actually plays.
  PatternStr := '';
  i := 1;
  while i <= Length(Txt) do
  begin
    if Txt[i] = ' ' then
    begin
      PatternStr := PatternStr + ' / ';
      Inc(i);
      Continue;
    end;
    Code := MorseForAt(Txt, i, Consumed);
    if Code <> '' then
      PatternStr := PatternStr + Code + ' ';
    Inc(i, Consumed);
  end;
  memSendPattern.Lines.Text := PatternStr;

  PlayText(Txt, Settings);
end;

{ ------------------------------------------------------------------ }
{ Random Text tab                                                     }
{ ------------------------------------------------------------------ }

function NormalizeWhitespace(const S: String): String;
var
  i: Integer;
begin
  Result := S;
  for i := 1 to Length(Result) do
    if (Result[i] = #9) or (Result[i] = #10) or (Result[i] = #13) then
      Result[i] := ' ';
end;

function GenerateRandomGroups(const Charset: String; TotalChars, GroupSize: Integer): String;
var
  i: Integer;
begin
  Result := '';
  for i := 1 to TotalChars do
  begin
    Result := Result + Charset[1 + Random(Length(Charset))];
    if (GroupSize > 0) and (i mod GroupSize = 0) and (i < TotalChars) then
      Result := Result + ' ';
  end;
end;

// Takes up to TotalChars characters starting at a random position in
// FullText (or the whole text if it's shorter than TotalChars).
function ExtractFileExcerpt(const FullText: String; TotalChars: Integer): String;
var
  Len, StartPos: Integer;
begin
  Len := Length(FullText);
  if Len = 0 then
  begin
    Result := '';
    Exit;
  end;
  if Len <= TotalChars then
  begin
    Result := FullText;
    Exit;
  end;
  StartPos := 1 + Random(Len - TotalChars + 1);
  Result := Copy(FullText, StartPos, TotalChars);
end;

// Splits on plain spaces without any quote/delimiter interpretation, so
// punctuation from a loaded file (quotes, commas, etc.) can't confuse it
// the way TStrings.DelimitedText sometimes does.
procedure SplitWords(const S: String; List: TStrings);
var
  i, Start: Integer;
begin
  List.Clear;
  Start := 1;
  for i := 1 to Length(S) + 1 do
  begin
    if (i > Length(S)) or (S[i] = ' ') then
    begin
      if i > Start then
        List.Add(Copy(S, Start, i - Start));
      Start := i + 1;
    end;
  end;
end;

// Counts how many actual Morse characters Text contains -- i.e. how many
// MorseForAt would hand a non-empty code to during playback. Spaces (word
// gaps) and any unsupported character are not counted, since neither one
// is itself a transmitted character. This is the same traversal
// BuildMorseAudio uses, kept in sync with it deliberately.
function CountMorseChars(const Text: String): Integer;
var
  i, Consumed: Integer;
  Code: String;
begin
  Result := 0;
  i := 1;
  while i <= Length(Text) do
  begin
    if Text[i] = ' ' then
    begin
      Inc(i);
      Continue;
    end;
    Code := MorseForAt(Text, i, Consumed);
    if Code <> '' then Inc(Result);
    Inc(i, Consumed);
  end;
end;

procedure TForm1.BuildRandomTab;
begin
  lblRandomInstructions := TLabel.Create(Self);
  lblRandomInstructions.Parent := tsRandom;
  lblRandomInstructions.Left := 16; lblRandomInstructions.Top := 16;
  lblRandomInstructions.Caption := 'Choose a source, then click Play. Each run uses 250 characters.';
  lblRandomInstructions.AutoSize := False;
  lblRandomInstructions.WordWrap := True;
  lblRandomInstructions.Width := 560; lblRandomInstructions.Height := 32;

  // TRadioButton/TCheckBox have no WordWrap property at all in LCL, and
  // also default to AutoSize=True (sizing to fit their Caption on one
  // line rather than respecting Width) -- so for these, the fix is a
  // generous explicit Width with AutoSize off, rather than wrapping.
  // Some translations of rbFileText in particular run close to 90
  // characters.
  rbLetters := TRadioButton.Create(Self);
  rbLetters.Parent := tsRandom;
  rbLetters.Left := 16; rbLetters.Top := 56;
  rbLetters.AutoSize := False;
  rbLetters.Width := 560; rbLetters.Height := 20;
  rbLetters.Caption := '250 random letters, in groups of 5';
  rbLetters.Checked := True;
  rbLetters.OnClick := @RandomModeClick;

  rbNumbers := TRadioButton.Create(Self);
  rbNumbers.Parent := tsRandom;
  rbNumbers.Left := 16; rbNumbers.Top := 80;
  rbNumbers.AutoSize := False;
  rbNumbers.Width := 560; rbNumbers.Height := 20;
  rbNumbers.Caption := '250 random numbers, in groups of 5';
  rbNumbers.OnClick := @RandomModeClick;

  rbFileText := TRadioButton.Create(Self);
  rbFileText.Parent := tsRandom;
  rbFileText.Left := 16; rbFileText.Top := 104;
  rbFileText.AutoSize := False;
  rbFileText.Width := 560; rbFileText.Height := 20;
  rbFileText.Caption := 'Load a text file and play 250 characters from a random position';
  rbFileText.OnClick := @RandomModeClick;

  btnBrowseFile := TButton.Create(Self);
  btnBrowseFile.Parent := tsRandom;
  btnBrowseFile.Left := 36; btnBrowseFile.Top := 128; btnBrowseFile.Width := 100;
  btnBrowseFile.Caption := 'Browse...';
  btnBrowseFile.Enabled := False;
  btnBrowseFile.OnClick := @BrowseFileClick;

  lblFileInfo := TLabel.Create(Self);
  lblFileInfo.Parent := tsRandom;
  lblFileInfo.Left := 144; lblFileInfo.Top := 132;
  lblFileInfo.Caption := 'No file loaded.';

  OpenDialog1 := TOpenDialog.Create(Self);

  // Classic HST-style competitions set speed directly in characters/min on
  // a 250-character text (the same length this tab already uses) rather
  // than in WPM -- WPM only maps cleanly onto cpm for PARIS-shaped text,
  // and a pure-digit group (every digit is a 5-element code) runs at a
  // noticeably lower cpm than a pure-letter group at the same WPM. This
  // lets a run be dialed to an exact cpm regardless of which source is
  // selected; it only affects this one Play run, not the Settings tab.
  //
  // The checkbox gets its own full-width row rather than sharing one with
  // the spinner -- some translations of its caption run long enough that
  // sharing a row risked the spinner overlapping the checkbox's own text.
  // The spinner and unit label sit on the row below instead, so there's
  // no horizontal collision regardless of caption length in any language.
  cbTargetRate := TCheckBox.Create(Self);
  cbTargetRate.Parent := tsRandom;
  cbTargetRate.Left := 16; cbTargetRate.Top := 160;
  cbTargetRate.AutoSize := False;
  cbTargetRate.Width := 560; cbTargetRate.Height := 20;
  cbTargetRate.Caption := 'Set an exact speed for this run (characters/min)';
  cbTargetRate.Checked := False;
  cbTargetRate.OnClick := @TargetRateClick;

  speTargetCPM := TSpinEdit.Create(Self);
  speTargetCPM.Parent := tsRandom;
  speTargetCPM.Left := 36; speTargetCPM.Top := 188; speTargetCPM.Width := 70;
  speTargetCPM.MinValue := 40; speTargetCPM.MaxValue := 300; speTargetCPM.Increment := 10;
  speTargetCPM.Value := 100;
  speTargetCPM.Enabled := False;

  lblCpmUnit := TLabel.Create(Self);
  lblCpmUnit.Parent := tsRandom;
  lblCpmUnit.Left := 112; lblCpmUnit.Top := 192;
  lblCpmUnit.Caption := 'characters/min';

  btnRandomPlay := TButton.Create(Self);
  btnRandomPlay.Parent := tsRandom;
  btnRandomPlay.Left := 16; btnRandomPlay.Top := 220; btnRandomPlay.Width := 90;
  btnRandomPlay.Caption := 'Play';
  btnRandomPlay.OnClick := @RandomPlayClick;

  btnRandomStop := TButton.Create(Self);
  btnRandomStop.Parent := tsRandom;
  btnRandomStop.Left := 112; btnRandomStop.Top := 220; btnRandomStop.Width := 90;
  btnRandomStop.Caption := 'Stop';
  btnRandomStop.Enabled := False;
  btnRandomStop.OnClick := @RandomStopClick;

  // Background on why this tab is built the way it is (250-character runs,
  // the actual-rate readout, the characters/min target) -- classic
  // High-Speed Telegraphy competition format, explained on demand rather
  // than cluttering the tab itself.
  btnContext := TButton.Create(Self);
  btnContext.Parent := tsRandom;
  btnContext.Left := 300; btnContext.Top := 220; btnContext.Width := 110;
  btnContext.Caption := 'Context';
  btnContext.OnClick := @ContextClick;

  lblRandomProgress := TLabel.Create(Self);
  lblRandomProgress.Parent := tsRandom;
  lblRandomProgress.Left := 16; lblRandomProgress.Top := 256;
  lblRandomProgress.Caption := '';

  lblRandomRate := TLabel.Create(Self);
  lblRandomRate.Parent := tsRandom;
  lblRandomRate.Left := 16; lblRandomRate.Top := 276;
  lblRandomRate.Caption := '';

  memRandomText := TMemo.Create(Self);
  memRandomText.Parent := tsRandom;
  memRandomText.Left := 16; memRandomText.Top := 300;
  memRandomText.Width := 560; memRandomText.Height := 180;
  memRandomText.ReadOnly := True;
  memRandomText.ScrollBars := ssVertical;
  memRandomText.WordWrap := True;
  memRandomText.Anchors := [akLeft, akTop, akRight, akBottom];
end;

procedure TForm1.RandomModeClick(Sender: TObject);
begin
  btnBrowseFile.Enabled := rbFileText.Checked;
end;

procedure TForm1.TargetRateClick(Sender: TObject);
begin
  speTargetCPM.Enabled := cbTargetRate.Checked;
end;

procedure TForm1.ContextClick(Sender: TObject);
begin
  ShowMessage(T(sContextInfo));
end;

procedure TForm1.BrowseFileClick(Sender: TObject);
var
  SL: TStringList;
begin
  if not OpenDialog1.Execute then Exit;

  SL := TStringList.Create;
  try
    try
      SL.LoadFromFile(OpenDialog1.FileName);
      LoadedFileText := NormalizeWhitespace(SL.Text);
      LoadedFileName := OpenDialog1.FileName;
      lblFileInfo.Caption := Format(T(sFileLoadedFmt),
        [ExtractFileName(LoadedFileName), Length(LoadedFileText)]);
    except
      on E: Exception do
      begin
        LoadedFileText := '';
        LoadedFileName := '';
        lblFileInfo.Caption := T(sCouldNotReadFile);
        ShowMessage(Format(T(sCouldNotReadFileFmt), [E.Message]));
      end;
    end;
  finally
    SL.Free;
  end;
end;

procedure TForm1.RandomPlayClick(Sender: TObject);
var
  Words: TStringList;
  Session: TWaveOutSession;
  i: Integer;
  RunSettings: TTrainerSettings;
  BaselineBuf: TAudioBuffer;
  BaselineDurationSec, BaselineCPM, ScaleFactor: Double;
  CharCount: Integer;
  NothingToPlayText: String;
begin
  if rbFileText.Checked and (LoadedFileText = '') then
  begin
    ShowMessage(T(sPleaseChooseFile));
    Exit;
  end;

  if rbLetters.Checked then
    RandomFullText := GenerateRandomGroups('ABCDEFGHIJKLMNOPQRSTUVWXYZ', 250, 5)
  else if rbNumbers.Checked then
    RandomFullText := GenerateRandomGroups('0123456789', 250, 5)
  else
    RandomFullText := ExtractFileExcerpt(LoadedFileText, 250);

  memRandomText.Lines.Text := RandomFullText;

  RunSettings := Settings;
  if cbTargetRate.Checked and (speTargetCPM.Value > 0) then
  begin
    // Measure what the Settings-tab WPM actually produces for THIS
    // specific text, then scale WPM (and Farnsworth, keeping their ratio)
    // so the run lands on the exact characters/min requested. Timing is
    // linear in 1/WPM, so one measurement is enough to solve for the
    // scale factor -- no need to search for it. This override is local to
    // this one Play run; it never touches the Settings tab's own values.
    CharCount := CountMorseChars(RandomFullText);
    if CharCount > 0 then
    begin
      BuildMorseAudio(BaselineBuf, RandomFullText, RunSettings);
      BaselineDurationSec := Length(BaselineBuf) / SAMPLE_RATE;
      if BaselineDurationSec > 0 then
      begin
        BaselineCPM := CharCount * 60.0 / BaselineDurationSec;
        if BaselineCPM > 0 then
        begin
          ScaleFactor := speTargetCPM.Value / BaselineCPM;
          RunSettings.WPM := Max(5, Round(Settings.WPM * ScaleFactor));
          RunSettings.FarnsworthWPM := Max(5, Round(Settings.FarnsworthWPM * ScaleFactor));
        end;
      end;
    end;
  end;

  UpdateRandomRateLabel(RunSettings);

  // Keep one audio device open for the whole run instead of opening and
  // closing it per group -- that per-call setup cost was making the gap
  // between groups noticeably larger than the configured WPM, especially
  // at higher speeds.
  if not OpenWaveSession(Session) then
  begin
    ShowMessage(T(sCouldNotOpenAudio));
    Exit;
  end;

  RandomRunning := True;
  RandomStopRequested := False;
  btnRandomPlay.Enabled := False;
  btnRandomStop.Enabled := True;
  rbLetters.Enabled := False;
  rbNumbers.Enabled := False;
  rbFileText.Enabled := False;
  btnBrowseFile.Enabled := False;
  cbTargetRate.Enabled := False;
  speTargetCPM.Enabled := False;

  NothingToPlayText := T(sNothingToPlay);
  Words := TStringList.Create;
  try
    SplitWords(RandomFullText, Words);
    if Words.Count = 0 then
      lblRandomProgress.Caption := NothingToPlayText
    else
      for i := 0 to Words.Count - 1 do
      begin
        if RandomStopRequested then Break;
        lblRandomProgress.Caption := Format(T(sPlayingFmt), [i + 1, Words.Count]);
        Application.ProcessMessages;
        if RandomStopRequested then Break;
        PlayTextOnSession(Session, Words[i] + ' ', RunSettings);
        Application.ProcessMessages;
      end;
  finally
    Words.Free;
    CloseWaveSession(Session);
  end;

  if RandomStopRequested then
    lblRandomProgress.Caption := T(sStopped)
  else if lblRandomProgress.Caption <> NothingToPlayText then
    lblRandomProgress.Caption := T(sDone);

  RandomRunning := False;
  btnRandomPlay.Enabled := True;
  btnRandomStop.Enabled := False;
  rbLetters.Enabled := True;
  rbNumbers.Enabled := True;
  rbFileText.Enabled := True;
  btnBrowseFile.Enabled := rbFileText.Checked;
  cbTargetRate.Enabled := True;
  speTargetCPM.Enabled := cbTargetRate.Checked;
end;

procedure TForm1.RandomStopClick(Sender: TObject);
begin
  RandomStopRequested := True;
end;

// Measures the actual throughput PlaySettings will produce for the
// current RandomFullText -- built from the real generated audio, not
// assumed from WPM -- and stores it for display (and for ApplyLocale to
// reformat if the UI language changes before the next Play). A uniform
// mix of random letters, and especially a pure-digit group (every digit
// is a 5-element Morse code), both run slower in characters/min than the
// same WPM would suggest for PARIS-shaped text, which is what this readout
// is for.
procedure TForm1.UpdateRandomRateLabel(const PlaySettings: TTrainerSettings);
var
  RateBuf: TAudioBuffer;
  DurationSec: Double;
  CharCount: Integer;
begin
  if RandomFullText = '' then
  begin
    HasRandomRate := False;
    RefreshRandomRateLabel;
    Exit;
  end;

  BuildMorseAudio(RateBuf, RandomFullText, PlaySettings);
  DurationSec := Length(RateBuf) / SAMPLE_RATE;
  CharCount := CountMorseChars(RandomFullText);

  if DurationSec > 0 then
  begin
    LastRandomCPM := CharCount * 60.0 / DurationSec;
    LastRandomWPM := LastRandomCPM / 5.0; // 1 "word" = 5 characters, by convention
    HasRandomRate := True;
  end
  else
    HasRandomRate := False;

  RefreshRandomRateLabel;
end;

procedure TForm1.RefreshRandomRateLabel;
begin
  if HasRandomRate then
    lblRandomRate.Caption := Format(T(sRandomActualRateFmt), [LastRandomCPM, LastRandomWPM])
  else
    lblRandomRate.Caption := '';
end;

{ ------------------------------------------------------------------ }
{ Settings tab                                                        }
{ ------------------------------------------------------------------ }

procedure TForm1.BuildSettingsTab;
var
  i: Integer;
begin
  lblCharSpeed := TLabel.Create(Self);
  lblCharSpeed.Parent := tsSettings;
  lblCharSpeed.Left := 16; lblCharSpeed.Top := 20;
  lblCharSpeed.Caption := 'Character speed (WPM):';

  speWPM := TSpinEdit.Create(Self);
  speWPM.Parent := tsSettings;
  speWPM.Left := 260; speWPM.Top := 16; speWPM.Width := 80;
  speWPM.MinValue := 5; speWPM.MaxValue := 60; speWPM.Value := 20;
  speWPM.OnChange := @SettingsChanged;

  cbUseFarnsworth := TCheckBox.Create(Self);
  cbUseFarnsworth.Parent := tsSettings;
  cbUseFarnsworth.Left := 16; cbUseFarnsworth.Top := 56;
  // TCheckBox has no WordWrap property and defaults to AutoSize=True
  // (sizing to fit its Caption on one line instead of respecting Width),
  // so some translations of this caption could otherwise run past the
  // checkbox's own box. AutoSize off + a generous fixed Width keeps it on
  // one line that fits every language.
  cbUseFarnsworth.AutoSize := False;
  cbUseFarnsworth.Width := 560; cbUseFarnsworth.Height := 20;
  cbUseFarnsworth.Caption := 'Use slower spacing between letters/words (Farnsworth method)';
  cbUseFarnsworth.Checked := False;
  cbUseFarnsworth.OnClick := @SettingsChanged;

  lblEffectiveSpeed := TLabel.Create(Self);
  lblEffectiveSpeed.Parent := tsSettings;
  lblEffectiveSpeed.Left := 36; lblEffectiveSpeed.Top := 88;
  lblEffectiveSpeed.Caption := 'Effective spacing speed (WPM):';

  speFarnsworth := TSpinEdit.Create(Self);
  speFarnsworth.Parent := tsSettings;
  speFarnsworth.Left := 260; speFarnsworth.Top := 84; speFarnsworth.Width := 80;
  speFarnsworth.MinValue := 5; speFarnsworth.MaxValue := 60; speFarnsworth.Value := 20;
  speFarnsworth.Enabled := False;
  speFarnsworth.OnChange := @SettingsChanged;

  lblToneFreq := TLabel.Create(Self);
  lblToneFreq.Parent := tsSettings;
  lblToneFreq.Left := 16; lblToneFreq.Top := 124;
  lblToneFreq.Caption := 'Tone frequency (Hz):';

  speFreq := TSpinEdit.Create(Self);
  speFreq.Parent := tsSettings;
  speFreq.Left := 260; speFreq.Top := 120; speFreq.Width := 80;
  speFreq.MinValue := 300; speFreq.MaxValue := 1200; speFreq.Increment := 50;
  speFreq.Value := 700;
  speFreq.OnChange := @SettingsChanged;

  lblFarnsworthExplain := TLabel.Create(Self);
  lblFarnsworthExplain.Parent := tsSettings;
  lblFarnsworthExplain.Left := 16; lblFarnsworthExplain.Top := 164;
  lblFarnsworthExplain.Caption := 'With Farnsworth spacing off (the default), every gap -- between ' +
    'letters, between groups/words, everywhere -- runs at the same speed ' +
    'as the letters themselves: true character speed, e.g. real 40 WPM ' +
    'throughout. Turn it on only if you want slower, beginner-friendly ' +
    'gaps while keeping each letter''s own sound realistic.';
  // *** This is the overflow bug: TLabel.AutoSize defaults to True, which
  // makes the label IGNORE WordWrap and Width entirely and render its
  // whole Caption as one long single line -- that line was running out
  // past the right edge of the form. Setting AutoSize to False is what
  // makes WordWrap/Width actually take effect; Height has to be set by
  // hand too, since LCL won't auto-grow it once AutoSize is off. 140px is
  // enough for the longest translation of this paragraph (around 7
  // wrapped lines) at the default UI font size. ***
  lblFarnsworthExplain.AutoSize := False;
  lblFarnsworthExplain.WordWrap := True;
  lblFarnsworthExplain.Width := 560; lblFarnsworthExplain.Height := 140;

  lblLanguage := TLabel.Create(Self);
  lblLanguage.Parent := tsSettings;
  lblLanguage.Left := 16; lblLanguage.Top := 320;
  lblLanguage.Caption := 'Language:';

  cboLanguage := TComboBox.Create(Self);
  cboLanguage.Parent := tsSettings;
  cboLanguage.Left := 260; cboLanguage.Top := 316; cboLanguage.Width := 200;
  cboLanguage.Style := csDropDownList;
  for i := 0 to LanguageCount - 1 do
    cboLanguage.Items.Add(LanguageName(TAppLanguage(i)));
  cboLanguage.ItemIndex := Ord(CurrentLang);
  cboLanguage.OnChange := @LanguageChanged;
end;

procedure TForm1.SettingsChanged(Sender: TObject);
begin
  if not cbUseFarnsworth.Checked then
  begin
    // Farnsworth off: spacing is FORCED equal to character speed on every
    // single settings change, full stop. There's no separate stored value
    // that can silently fall out of sync -- this is what guarantees
    // "practice at a real N WPM" actually means N WPM everywhere,
    // including the gaps between groups/words.
    speFarnsworth.Enabled := False;
    speFarnsworth.Value := speWPM.Value;
  end
  else
  begin
    speFarnsworth.Enabled := True;
    if speFarnsworth.Value > speWPM.Value then
      speFarnsworth.Value := speWPM.Value;
  end;

  Settings.WPM := speWPM.Value;
  Settings.FarnsworthWPM := speFarnsworth.Value;
  Settings.Freq := speFreq.Value;
end;

procedure TForm1.LanguageChanged(Sender: TObject);
begin
  if cboLanguage.ItemIndex < 0 then Exit;
  CurrentLang := TAppLanguage(cboLanguage.ItemIndex);
  ApplyLocale;
end;

{ ------------------------------------------------------------------ }
{ Applies every translated caption in the current language. Called once  }
{ at startup (after the tabs are built) and again whenever the Settings- }
{ tab language dropdown changes.                                         }
{ ------------------------------------------------------------------ }

procedure TForm1.ApplyLocale;
begin
  Caption := T(sAppTitle);

  tsCopy.Caption := T(sTabCopy);
  tsKoch.Caption := T(sTabKoch);
  tsSend.Caption := T(sTabSend);
  tsRandom.Caption := T(sTabRandom);
  tsSettings.Caption := T(sTabSettings);

  // Copy Practice tab
  lblCopyInstructions.Caption := T(sCopyInstructions);
  btnCopyStart.Caption := T(sStart);
  btnCopyStop.Caption := T(sStop);
  lblCopyYourAnswer.Caption := T(sYourAnswer);
  UpdateCopyScoreLabel;

  // Koch Trainer tab
  lblKochInstructions.Caption := T(sKochInstructions);
  lblKochChars.Caption := Format(T(sKochCharactersFmt), [Copy(KochOrder, 1, KochLevel)]);
  btnKochStart.Caption := T(sStartRound);
  btnKochStop.Caption := T(sStop);
  lblKochYourAnswer.Caption := T(sYourAnswer);
  UpdateKochScoreLabel;

  // Send / Playback tab
  lblSendInstructions.Caption := T(sSendInstructions);
  btnSendPlay.Caption := T(sPlay);
  lblMorsePatternLabel.Caption := T(sMorsePattern);

  // Random Text tab
  lblRandomInstructions.Caption := T(sRandomInstructions);
  rbLetters.Caption := T(sRandomLetters);
  rbNumbers.Caption := T(sRandomNumbers);
  rbFileText.Caption := T(sRandomFileText);
  btnBrowseFile.Caption := T(sBrowse);
  if LoadedFileName <> '' then
    lblFileInfo.Caption := Format(T(sFileLoadedFmt), [ExtractFileName(LoadedFileName), Length(LoadedFileText)])
  else
    lblFileInfo.Caption := T(sNoFileLoaded);
  OpenDialog1.Title := T(sSelectTextFile);
  OpenDialog1.Filter := T(sFilterTextFiles) + ' (*.txt)|*.txt|' + T(sFilterAllFiles) + '|*.*';
  cbTargetRate.Caption := T(sUseTargetRate);
  lblCpmUnit.Caption := T(sCpmUnit);
  btnRandomPlay.Caption := T(sPlay);
  btnRandomStop.Caption := T(sStop);
  btnContext.Caption := T(sContextButton);
  RefreshRandomRateLabel;

  // Settings tab
  lblCharSpeed.Caption := T(sCharSpeedLabel);
  cbUseFarnsworth.Caption := T(sUseFarnsworth);
  lblEffectiveSpeed.Caption := T(sEffectiveSpeedLabel);
  lblToneFreq.Caption := T(sToneFreqLabel);
  lblFarnsworthExplain.Caption := T(sFarnsworthExplain);
  lblLanguage.Caption := T(sLanguageLabel);
end;

end.
