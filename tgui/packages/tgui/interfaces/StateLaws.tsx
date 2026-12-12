import { useEffect, useState } from 'react';

import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Law = {
  enabled: number;
  text: string;
};

type PresetLaw = {
  laws: string[];
  name: string;
};

type Data = {
  freeform: number;
  freeform_editing_unlocked: number;
  has_linked_ai: number;
  preset_laws: PresetLaw[];
  radio_key: string;
  selected_laws: Law[];
};

export const StateLaws = () => {
  const { act, data } = useBackend<Data>();
  const {
    freeform,
    freeform_editing_unlocked,
    has_linked_ai,
    preset_laws,
    radio_key,
    selected_laws,
  } = data;
  const [editedLaws, setEditedLaws] = useState('');
  const [radioKey, setRadioKey] = useState(radio_key);

  useEffect(() => {
    setEditedLaws((selected_laws ?? []).map((law) => law.text).join('\n'));
  }, [selected_laws, freeform_editing_unlocked]);

  useEffect(() => setRadioKey(radio_key), [radio_key]);

  return (
    <ClassicWindow width={500} height={600} scrollable>
      <div className="item">
        <div className="itemLabel">Mode:</div>
        <div className="itemContent">
          <ClassicButton
            icon="gear"
            className="floatRight"
            onClick={() => act('toggle_mode')}
          >
            Toggle mode
          </ClassicButton>
          {freeform ? 'Freeform' : 'Standard'}
        </div>
      </div>

      <div className="item">
        <div className="statusDisplay">
          {freeform ? (
            <>
              <span className="red">
                <b>
                  LYING ABOUT YOUR LAWS MAY BE AGAINST YOUR LAWSET. DO NOT LIE
                  UNLESS YOU ARE CERTAIN YOUR LAWSET OR CIRCUMSTANCES PERMIT IT.
                </b>
              </span>
              <br />
              <br />
              Examples of this are Syndicate subversion (emag) and lawsets that
              do not force you to serve carbons, such as Corporate (but
              you&apos;d better have a good reason.){' '}
              <b>Asimov silicons usually can not lie about their laws.</b>
              <br />
              {'\ufffd\ufffd'}
              <br />
              Breaking this rule will get you bwoinked, jobbanned, or worse. If
              you don&apos;t need to lie, use the standard State Laws
              functionality.
            </>
          ) : (
            <>
              This interface lets you state your current laws by speaking them
              out, optionally on the radio.
              <br />
              <br />
              Select the laws you wish to state below, then choose the radio
              channel you wish to output on and click on <i>State Laws</i> to
              speak them out. Note that some radio channels may not be available
              to you: if this is the case, you will state your laws off-radio.
              <br />
              <br />
              If you require more advanced control over which laws to state and
              how, use the Freeform mode by toggling it in the top right.
            </>
          )}
        </div>
      </div>

      {!!freeform && (
        <div className="item">
          <div className="line">
            <h3>Preset lawsets</h3>
          </div>
          <div className="itemContentWide">
            {!!has_linked_ai && (
              <ClassicButton onClick={() => act('reset_to_ai_laws')}>
                (Use laws from linked AI)
              </ClassicButton>
            )}
            {preset_laws.map((preset, index) => (
              <ClassicButton
                key={preset.name}
                onClick={() =>
                  act('preset_law_select', {
                    preset_law_select: index + 1,
                  })
                }
              >
                {preset.name}
              </ClassicButton>
            ))}
          </div>
        </div>
      )}

      <div className="item">
        <div className="line">
          <ClassicButton
            icon="arrowreturn-1-w"
            className="floatRight"
            onClick={() => act('reset_laws')}
          >
            Reset
          </ClassicButton>
          {!!freeform && !freeform_editing_unlocked && (
            <ClassicButton
              icon="gear"
              className="floatRight"
              onClick={() => act('freeform_edit_toggle')}
            >
              Edit
            </ClassicButton>
          )}
          {!!freeform && !!freeform_editing_unlocked && (
            <ClassicButton
              icon="disk"
              className="floatRight"
              onClick={() => act('edited_laws', { edited_laws: editedLaws })}
            >
              Save
            </ClassicButton>
          )}
          <h3 style={{ clear: 'left', display: 'inline' }}>
            Currently selected laws
          </h3>
        </div>
        {!freeform_editing_unlocked ? (
          <div className="statusDisplay">
            {(selected_laws ?? []).map((law, index) => (
              <div className="line" key={index}>
                {law.enabled ? (
                  <ClassicButton
                    className="greenBackground"
                    onClick={() =>
                      act('toggle_law_enable', {
                        toggle_law_enable: index + 1,
                      })
                    }
                  >
                    On
                  </ClassicButton>
                ) : (
                  <ClassicButton
                    className="redBackground"
                    onClick={() =>
                      act('toggle_law_enable', {
                        toggle_law_enable: index + 1,
                      })
                    }
                  >
                    Off
                  </ClassicButton>
                )}
                <div className="statusValue">{law.text}</div>
              </div>
            ))}
            {!(selected_laws ?? []).length && (
              <div className="line">
                <div className="statusValue dark">(no laws found)</div>
              </div>
            )}
          </div>
        ) : (
          <textarea
            rows={10}
            cols={50}
            className="statusDisplay"
            style={{ width: '100%', padding: 0, overflow: 'hidden' }}
            value={editedLaws}
            onChange={(event) => setEditedLaws(event.target.value)}
          />
        )}
      </div>

      <div className="item">
        <div className="line">
          <ClassicButton
            icon="volume-on"
            onClick={() => act('speak_laws', { radio_key: radioKey })}
          >
            State Laws
          </ClassicButton>
        </div>
        <div className="line">
          Radio key:{' '}
          <input
            type="text"
            maxLength={2}
            size={2}
            value={radioKey}
            onChange={(event) => setRadioKey(event.target.value)}
          />
        </div>
      </div>
    </ClassicWindow>
  );
};
