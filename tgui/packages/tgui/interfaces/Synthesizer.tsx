import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Data = {
  basic_options: {
    BPM: number;
    cur_instrument: string;
    octave_range: {
      max: number;
      min: number;
    };
    transposition: number;
    volume: number;
  };
  playback: {
    autorepeat: number;
    playing: number;
    three_dimensional_sound: number;
  };
  show: {
    playback: number;
  };
  sustain: {
    linear_decay_active: number;
    soft_coeff: number;
    sustain_timer: number;
  };
};

export const Synthesizer = () => {
  const { act, data } = useBackend<Data>();
  const { basic_options, playback, show, sustain } = data;

  return (
    <ClassicWindow width={600} height={500} scrollable>
      <div className="item">
        <ClassicButton onClick={() => act('newsong')}>
          Start new song
        </ClassicButton>
        <ClassicButton onClick={() => act('import')}>Import song</ClassicButton>
      </div>

      {!!show.playback && (
        <>
          <h3>Player</h3>
          <div className="item">
            <div className="itemLabel">Playback:</div>
            <div className="itemContent">
              <ClassicButton
                selected={!!playback.playing}
                onClick={() => act('play', { value: 1 })}
              >
                Play
              </ClassicButton>
              <ClassicButton
                selected={!playback.playing}
                onClick={() => act('play', { value: 0 })}
              >
                Stop
              </ClassicButton>
            </div>
          </div>

          <div className="item">
            <div className="itemLabel">Autorepeat:</div>
            <div className="itemContent">
              <ClassicButton
                selected={!!playback.autorepeat}
                onClick={() => act('autorepeat', { value: 1 })}
              >
                On
              </ClassicButton>
              <ClassicButton
                selected={!playback.autorepeat}
                onClick={() => act('autorepeat', { value: 0 })}
              >
                Off
              </ClassicButton>
            </div>
          </div>

          <div className="item">
            <div className="itemLabel">3D sound:</div>
            <div className="itemContent">
              <ClassicButton
                selected={!!playback.three_dimensional_sound}
                onClick={() => act('3d_sound', { value: 1 })}
              >
                On
              </ClassicButton>
              <ClassicButton
                selected={!playback.three_dimensional_sound}
                onClick={() => act('3d_sound', { value: 0 })}
              >
                Off
              </ClassicButton>
            </div>
          </div>
        </>
      )}

      <h3>Basic options</h3>
      <div className="item">
        <div className="itemLabel">Volume:</div>
        <div className="itemContent">
          <ClassicButton onClick={() => act('volume', { value: -10 })}>
            --
          </ClassicButton>
          <ClassicButton onClick={() => act('volume', { value: -1 })}>
            -
          </ClassicButton>
          <ClassicDisplayBar value={basic_options.volume} min={0} max={100} />
          <ClassicButton onClick={() => act('volume', { value: 1 })}>
            +
          </ClassicButton>
          <ClassicButton onClick={() => act('volume', { value: 10 })}>
            ++
          </ClassicButton>
        </div>
      </div>

      <div className="item">
        <div className="itemLabel">Instrument:</div>
        <div className="itemContent">
          <ClassicButton onClick={() => act('instrument')}>
            {basic_options.cur_instrument}
          </ClassicButton>
        </div>
      </div>

      <div className="item">
        <div className="itemLabel">BPM:</div>
        <div className="itemContent" style={{ textAlign: 'left' }}>
          <ClassicButton onClick={() => act('tempo', { value: 1 })}>
            -
          </ClassicButton>
          <div style={{ float: 'left', width: '50px', textAlign: 'center' }}>
            {basic_options.BPM}
          </div>
          <ClassicButton onClick={() => act('tempo', { value: -1 })}>
            +
          </ClassicButton>
        </div>
      </div>

      <div className="item">
        <div className="itemLabel">Transposition:</div>
        <div className="itemContent">
          <ClassicButton onClick={() => act('transposition', { value: -1 })}>
            -
          </ClassicButton>
          <div style={{ float: 'left', width: '20px', textAlign: 'center' }}>
            {basic_options.transposition}
          </div>
          <ClassicButton onClick={() => act('transposition', { value: 1 })}>
            +
          </ClassicButton>
        </div>
      </div>

      <div className="item">
        <div className="itemLabel">Octave range:</div>
        <div className="itemContent">
          <div className="itemLabel">
            MIN: {basic_options.octave_range.min}
            <ClassicButton onClick={() => act('min_octave', { value: -1 })}>
              -
            </ClassicButton>
            <ClassicButton onClick={() => act('min_octave', { value: 1 })}>
              +
            </ClassicButton>
          </div>
          <div className="itemLabel">
            MAX: {basic_options.octave_range.max}
            <ClassicButton onClick={() => act('max_octave', { value: -1 })}>
              -
            </ClassicButton>
            <ClassicButton onClick={() => act('max_octave', { value: 1 })}>
              +
            </ClassicButton>
          </div>
        </div>
      </div>

      <h3>Sustain</h3>
      <div className="item">
        <div className="itemLabel">Exponential decay:</div>
        <div className="itemContent">
          <ClassicButton
            selected={!sustain.linear_decay_active}
            onClick={() => act('decay', { value: 0 })}
          >
            On
          </ClassicButton>
          <ClassicButton
            selected={!!sustain.linear_decay_active}
            onClick={() => act('decay', { value: 1 })}
          >
            Off
          </ClassicButton>
        </div>
      </div>
      {!!sustain.linear_decay_active ? (
        <div className="item">
          <div className="itemLabel">Sustain timer:</div>
          <div className="itemContent">
            <ClassicButton onClick={() => act('sustain_timer', { value: -10 })}>
              --
            </ClassicButton>
            <ClassicButton onClick={() => act('sustain_timer', { value: -1 })}>
              -
            </ClassicButton>
            <div style={{ float: 'left', textAlign: 'center', width: '20px' }}>
              {sustain.sustain_timer}
            </div>
            <ClassicButton onClick={() => act('sustain_timer', { value: 1 })}>
              +
            </ClassicButton>
            <ClassicButton onClick={() => act('sustain_timer', { value: 10 })}>
              ++
            </ClassicButton>
          </div>
        </div>
      ) : (
        <div className="item">
          <div className="itemLabel">Exponential value:</div>
          <div className="itemContent">
            {sustain.soft_coeff}
            <ClassicButton onClick={() => act('soft_coeff', { value: 1 })}>
              Change
            </ClassicButton>
          </div>
        </div>
      )}
    </ClassicWindow>
  );
};
