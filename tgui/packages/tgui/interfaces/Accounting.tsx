import { useState } from 'react';

import { useBackend } from '../backend';
import { ClassicWindow } from '../layouts';

type Data = {
  currentqueryname: string;
  minuend: number;
  nextquery: string;
  oldentry: number | null;
  oldgood: number;
  oldquery: string | null;
  savings: number;
  subtrahend: number;
};

const inputStyle = {
  backgroundColor: '#ffffff',
  border: '2px inset #d4d0c8',
  color: '#000000',
  fontFamily: 'Verdana, Geneva, sans-serif',
  fontSize: '12px',
  padding: '1px 2px',
};

const buttonStyle = {
  backgroundColor: '#d4d0c8',
  border: '2px outset #d4d0c8',
  color: '#000000',
  fontFamily: 'Verdana, Geneva, sans-serif',
  fontSize: '12px',
  padding: '1px 6px',
};

export const Accounting = () => {
  const { act, data } = useBackend<Data>();
  const {
    currentqueryname,
    minuend,
    nextquery,
    oldentry,
    oldgood,
    oldquery,
    savings,
    subtrahend,
  } = data;
  const [difference, setDifference] = useState('');

  return (
    <ClassicWindow width={600} height={500} scrollable>
      <div className="statusDisplay">
        <div className="item">Record to Present</div>
        <div className="item">
          <div className="itemLabel">Savings (Current Cycle)</div>
          <div className="itemContent">{savings}</div>
        </div>
        <div className="item">
          <div className="itemLabel">Last Query</div>
          {oldgood === -1 ? (
            <div className="itemContent">
              <span className="average">No queries this cycle</span>
            </div>
          ) : (
            <>
              <div className="itemContent">{oldquery}</div>
              <div className="itemLabel">Last Entry</div>
              <div className="itemContent">
                <span className={oldgood === 1 ? 'good' : 'bad'}>
                  {oldentry}
                </span>
              </div>
            </>
          )}
        </div>
      </div>

      <div className="statusDisplay">
        <div className="item">
          <h2>Overages for {currentqueryname}</h2>
        </div>
        <div className="item">
          <div className="itemLabel">Projected Costs</div>
          <div className="itemContent">{minuend}</div>
        </div>
        <div className="item">
          <div className="itemLabel">Actual Costs</div>
          <div className="itemContent">{subtrahend}</div>
        </div>
        <form
          onSubmit={(event) => {
            event.preventDefault();
            act('reg', { reg: difference });
          }}
        >
          <div className="item">
            <div className="itemLabel">Difference</div>
            <div className="itemContent">
              <input
                type="text"
                value={difference}
                style={inputStyle}
                onChange={(event) => setDifference(event.target.value)}
              />
              <input type="submit" value="Solve" style={buttonStyle} />
            </div>
          </div>
        </form>
      </div>

      <div className="statusDisplay">
        <div className="item">
          <h2>Next</h2>
        </div>
        <div className="itemLabel">
          <span className="average">Next Query</span>
        </div>
        <div className="itemContent">
          <span className="average">{nextquery}</span>
        </div>
      </div>
    </ClassicWindow>
  );
};
