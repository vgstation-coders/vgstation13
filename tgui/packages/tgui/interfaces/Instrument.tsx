import { useEffect, useState } from 'react';

import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Data = {
  bpm: number;
  lines: string[];
  octave: number;
  recording: number;
  repeat: number;
  show_edithelp: number;
  show_playhelp: number;
  ticklag: number;
};

type KeyNote = {
  note: number;
  octaveDelta: number;
  sharp: string;
};

const KEY_NOTES: Record<string, KeyNote> = {
  q: { note: 3, sharp: 'n', octaveDelta: 0 },
  '2': { note: 3, sharp: 's', octaveDelta: 0 },
  w: { note: 4, sharp: 'n', octaveDelta: 0 },
  '3': { note: 4, sharp: 's', octaveDelta: 0 },
  e: { note: 5, sharp: 'n', octaveDelta: 0 },
  r: { note: 6, sharp: 'n', octaveDelta: 0 },
  '5': { note: 6, sharp: 's', octaveDelta: 0 },
  t: { note: 7, sharp: 'n', octaveDelta: 0 },
  '6': { note: 7, sharp: 's', octaveDelta: 0 },
  y: { note: 1, sharp: 'n', octaveDelta: 0 },
  '7': { note: 1, sharp: 's', octaveDelta: 0 },
  u: { note: 2, sharp: 'n', octaveDelta: 0 },
  z: { note: 3, sharp: 'n', octaveDelta: -1 },
  s: { note: 3, sharp: 's', octaveDelta: -1 },
  x: { note: 4, sharp: 'n', octaveDelta: -1 },
  d: { note: 4, sharp: 's', octaveDelta: -1 },
  c: { note: 5, sharp: 'n', octaveDelta: -1 },
  v: { note: 6, sharp: 'n', octaveDelta: -1 },
  g: { note: 6, sharp: 's', octaveDelta: -1 },
  b: { note: 7, sharp: 'n', octaveDelta: -1 },
  h: { note: 7, sharp: 's', octaveDelta: -1 },
  n: { note: 1, sharp: 'n', octaveDelta: -1 },
  j: { note: 1, sharp: 's', octaveDelta: -1 },
  m: { note: 2, sharp: 'n', octaveDelta: -1 },
  ',': { note: 3, sharp: 'n', octaveDelta: 0 },
  i: { note: 3, sharp: 'n', octaveDelta: 1 },
};

const KEYBOARD = [
  ['C', '(Z)', false],
  ['C#', '(S)', true],
  ['D', '(X)', false],
  ['D#', '(D)', true],
  ['E', '(C)', false],
  ['F', '(V)', false],
  ['F#', '(G)', true],
  ['G', '(B)', false],
  ['G#', '(H)', true],
  ['A', '(N)', false],
  ['A#', '(J)', true],
  ['B', '(M)', false],
  ['C', '(,/Q)', false],
  ['C#', '(2)', true],
  ['D', '(W', false],
  ['D#', '(3)', true],
  ['E', '(E)', false],
  ['F', '(R)', false],
  ['F#', '(5)', true],
  ['G', '(T)', false],
  ['G#', '(6)', true],
  ['A', '(Y)', false],
  ['A#', '(7)', true],
  ['B', '(U)', false],
  ['C', '(I)', false],
] as const;

export const Instrument = () => {
  const { act, data } = useBackend<Data>();
  const {
    bpm,
    lines,
    octave,
    recording,
    repeat,
    show_edithelp,
    show_playhelp,
  } = data;
  const [activeChord, setActiveChord] = useState<{
    chord: number;
    line: number;
  } | null>(null);

  // DM highlights the chord that is currently playing, as the NanoUI window did.
  useEffect(() => {
    Byond.subscribeTo('activeChord', (payload: { chord: number; line: number }) => {
      setActiveChord(payload);
    });
  }, []);

  useEffect(() => {
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.ctrlKey || event.altKey || event.metaKey) {
        return;
      }
      if (event.key === '-') {
        event.preventDefault();
        act('decrease_octave');
        return;
      }
      if (event.key === '=') {
        event.preventDefault();
        act('increase_octave');
        return;
      }
      const mapped = KEY_NOTES[event.key.toLowerCase()];
      if (!mapped) {
        return;
      }
      event.preventDefault();
      act('play_note', {
        play_note: mapped.note,
        play_sharp: mapped.sharp,
        play_oct: octave + mapped.octaveDelta,
      });
    };
    document.addEventListener('keydown', onKeyDown);
    return () => document.removeEventListener('keydown', onKeyDown);
  }, [act, octave]);

  return (
    <ClassicWindow width={800} height={600} scrollable>
      <div className="item">
        <h3>Playback</h3>
        <div className="item">
          <ClassicButton onClick={() => act('play')}>Play</ClassicButton>
          <ClassicButton onClick={() => act('stop')}>Stop</ClassicButton>
          {recording ? (
            <ClassicButton onClick={() => act('toggle_recording')}>
              Stop recording
            </ClassicButton>
          ) : (
            <ClassicButton onClick={() => act('toggle_recording')}>
              Start recording
            </ClassicButton>
          )}{' '}
          Input octave:
          <ClassicButton onClick={() => act('decrease_octave')}>
            -
          </ClassicButton>
          {octave}
          <ClassicButton onClick={() => act('increase_octave')}>
            +
          </ClassicButton>
        </div>
        <div className="item">
          Repeat Song:
          <ClassicButton onClick={() => act('repeat', { repeat: -10 })}>
            --
          </ClassicButton>
          <ClassicButton onClick={() => act('repeat', { repeat: -1 })}>
            -
          </ClassicButton>
          {repeat} times
          <ClassicButton onClick={() => act('repeat', { repeat: 1 })}>
            +
          </ClassicButton>
          <ClassicButton onClick={() => act('repeat', { repeat: 10 })}>
            ++
          </ClassicButton>
        </div>
        <div className="item">
          Tempo:{' '}
          <ClassicButton onClick={() => act('tempo', { tempo: data.ticklag })}>
            -
          </ClassicButton>{' '}
          {bpm} BPM{' '}
          <ClassicButton onClick={() => act('tempo', { tempo: -data.ticklag })}>
            +
          </ClassicButton>
        </div>
      </div>

      <div className="item">
        {show_playhelp ? (
          <>
            <ClassicButton onClick={() => act('toggle_playhelp')}>
              Hide Help
            </ClassicButton>
            <div className="line">
              Press - to decrease playing octave and = to increase it.
              <br />
              Click &quot;Start recording&quot; to record keyboard inputs. The
              new line will be added when you click &quot;Stop recording&quot;.
              <br />
              The following keys represent these notes:
              <br />
              <table style={{ height: '50px', background: 'black' }}>
                <tbody>
                  <tr>
                    {KEYBOARD.map(([note, key, sharp]) => (
                      <td
                        key={`${note}-${key}`}
                        style={{
                          background: sharp ? 'black' : 'white',
                          color: sharp ? 'white' : 'black',
                        }}
                      >
                        {note}
                        <br />
                        {key}
                      </td>
                    ))}
                  </tr>
                </tbody>
              </table>
            </div>
          </>
        ) : (
          <ClassicButton onClick={() => act('toggle_playhelp')}>
            Show Help
          </ClassicButton>
        )}
      </div>

      <div className="item">
        <h3>Editing</h3>
        <div className="item">
          <ClassicButton onClick={() => act('newsong')}>New Song</ClassicButton>
          <ClassicButton onClick={() => act('import')}>
            Import Song
          </ClassicButton>
        </div>
        <div className="item" id="lines">
          <table>
            <tbody>
              {lines.map((line, index) => {
                const chords = line.split(',');
                return (
                  <tr key={index}>
                    <td>Line {index + 1}: </td>
                    <td>
                      {chords.map((chord, chordIndex) => (
                        <div
                          className={
                            'chord' +
                            (activeChord &&
                            activeChord.line === index + 1 &&
                            activeChord.chord === chordIndex + 1
                              ? ' activeChord'
                              : '')
                          }
                          key={chordIndex}
                        >
                          {chord}
                        </div>
                      ))}
                    </td>
                    <td>
                      <ClassicButton
                        onClick={() =>
                          act('modifyline', { modifyline: index + 1 })
                        }
                      >
                        Modify
                      </ClassicButton>
                      <ClassicButton
                        onClick={() =>
                          act('deleteline', { deleteline: index + 1 })
                        }
                      >
                        Delete
                      </ClassicButton>
                      {index !== 0 && (
                        <ClassicButton
                          onClick={() =>
                            act('moveline', {
                              moveline: index + 1,
                              dir: -1,
                            })
                          }
                        >
                          Up
                        </ClassicButton>
                      )}
                      {index < lines.length - 1 && (
                        <ClassicButton
                          onClick={() =>
                            act('moveline', {
                              moveline: index + 1,
                              dir: 1,
                            })
                          }
                        >
                          Down
                        </ClassicButton>
                      )}
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
        <ClassicButton onClick={() => act('newline')}>Add Line</ClassicButton>
      </div>

      <div className="item">
        {show_edithelp ? (
          <>
            <ClassicButton onClick={() => act('toggle_edithelp')}>
              Hide Help
            </ClassicButton>
            <div className="line">
              Lines are a series of chords, separated by commas (,), each with
              notes seperated by hyphens (-).
              <br />
              Every note in a chord will play together, with chord timed by the
              tempo.
              <br />
              <br />
              Notes are played by the names of the note, and optionally, the
              accidental, and/or the octave number.
              <br />
              By default, every note is natural and in octave 3. Defining
              otherwise is remembered for each note.
              <br />
              Example: <i>C,D,E,F,G,A,B</i> will play a C major scale.
              <br />
              After a note has an accidental placed, it will be remembered:{' '}
              <i>C,C4,C,C3</i> is C3,C4,C4,C3
              <br />
              Chords can be played simply by seperating each note with a hyphon:{' '}
              <i>A-C#,Cn-E,E-G#,Gn-B</i>
              <br />A pause may be denoted by an empty chord: <i>C,E,,C,G</i>
              <br />
              To make a chord be a different time, end it with /x, where the
              chord length will be length defined by tempo / x: <i>C,G/2,E/4</i>
              <br />
              Combined, an example is: <i>E-E4/4,F#/2,G#/8,B/8,E3-E4/4</i>
              <br />
              Lines may be up to 50 characters.
              <br />A song may only contain up to 50 lines.
            </div>
          </>
        ) : (
          <ClassicButton onClick={() => act('toggle_edithelp')}>
            Show Help
          </ClassicButton>
        )}
      </div>
    </ClassicWindow>
  );
};
