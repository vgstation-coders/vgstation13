import { useEffect, useState } from 'react';

import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Job = {
  display_name: string;
  job: string;
};

type Access = {
  allowed: number;
  desc: string;
  ref: number;
};

type Region = {
  accesses: Access[];
  name: string;
};

type Skin = {
  display_name: string;
  skin: string;
};

type Data = {
  account_number: number | null;
  all_centcom_access: Access[] | null;
  authenticated: number;
  card_skins: Skin[];
  cargo_jobs: Job[];
  cent_card_skins: Skin[];
  centcom_access: number;
  centcom_jobs: Job[];
  civilian_jobs: Job[];
  current_skin?: string;
  engineering_jobs: Job[];
  has_modify: number;
  head_jobs: Job[];
  manifest: string | null;
  medical_jobs: Job[];
  mode: number;
  printing: number;
  regions: Region[] | null;
  scan_name: string;
  science_jobs: Job[];
  security_jobs: Job[];
  station_name: string;
  target_bio: string;
  target_name: string;
  target_owner: string;
  target_rank: string;
};

const accessSpan = (desc: string) => (
  <span dangerouslySetInnerHTML={{ __html: desc }} />
);

export const IdentificationComputer = () => {
  const { act, data } = useBackend<Data>();
  const [showJobs, setShowJobs] = useState(false);
  const [targetOwner, setTargetOwner] = useState(data.target_owner);
  const [accountNumber, setAccountNumber] = useState(
    data.account_number !== null ? String(data.account_number) : '',
  );

  useEffect(() => setTargetOwner(data.target_owner), [data.target_owner]);
  useEffect(() => {
    setAccountNumber(
      data.account_number !== null ? String(data.account_number) : '',
    );
  }, [data.account_number]);

  if (data.printing) {
    return (
      <ClassicWindow width={800} height={700} scrollable>
        <h5 className="average">The computer is currently busy.</h5>
        <div className="notice">
          <center>
            <span className="bad">Printing...</span>
          </center>
        </div>
        <p>Thank you for your patience!</p>
      </ClassicWindow>
    );
  }

  return (
    <ClassicWindow width={800} height={700} scrollable>
      <ClassicButton
        icon="home"
        disabled={!data.mode}
        onClick={() => act('mode', { mode_target: 0 })}
      >
        Access Modification
      </ClassicButton>
      <ClassicButton
        icon="folder-open"
        disabled={!!data.mode}
        onClick={() => act('mode', { mode_target: 1 })}
      >
        Crew Manifest
      </ClassicButton>
      <ClassicButton
        icon="print"
        disabled={!data.mode && !data.has_modify}
        onClick={() => act('print')}
      >
        {data.mode ? 'Print Manifest' : 'Print Access Report'}
      </ClassicButton>

      {data.mode ? (
        <>
          <div className="item">
            <h2>Crew Manifest</h2>
          </div>
          <div
            className="item"
            dangerouslySetInnerHTML={{ __html: data.manifest ?? '' }}
          />
        </>
      ) : (
        <>
          <div className="item">
            <h2>Access Modification</h2>
          </div>

          <div className="item">
            <div className="itemLabel">Target Identity:</div>
            <div className="itemContent">
              <ClassicButton icon="eject" onClick={() => act('modify')}>
                {data.target_name}
              </ClassicButton>
            </div>
          </div>
          <div className="item">
            <div className="itemLabel">Authorized Identity:</div>
            <div className="itemContent">
              <ClassicButton icon="eject" onClick={() => act('scan')}>
                {data.scan_name}
              </ClassicButton>
            </div>
          </div>

          <br />
          <hr />

          {!data.authenticated && (
            <>
              <span className="alert">
                <i>Please insert the IDs into the terminal to proceed.</i>
              </span>
              <br />
            </>
          )}

          {!!data.authenticated && !!data.has_modify && (
            <>
              <div className="item">
                <h2>Details</h2>
              </div>

              <div className="item">
                <div className="itemLabel">Registered Name:</div>
                <div className="itemContent">
                  <input
                    type="text"
                    value={targetOwner}
                    onChange={(event) => setTargetOwner(event.target.value)}
                  />{' '}
                  <input
                    type="submit"
                    value="Rename"
                    onClick={() => act('reg', { reg: targetOwner })}
                  />
                </div>
              </div>

              <div className="item">
                <div className="itemLabel">Account Number:</div>
                <div className="itemContent">
                  <input
                    type="text"
                    value={accountNumber}
                    onChange={(event) => setAccountNumber(event.target.value)}
                  />{' '}
                  <input
                    type="submit"
                    value="Modify"
                    onClick={() => act('account', { account: accountNumber })}
                  />
                </div>
              </div>

              <div className="item">
                <div className="itemLabel">Biometrics:</div>
                <div className="itemContent">{data.target_bio}</div>
              </div>

              <div className="item">
                <h2>Assignment</h2>
              </div>

              <div className="item">
                <span>
                  <a
                    href="#"
                    onClick={(event) => {
                      event.preventDefault();
                      setShowJobs(!showJobs);
                    }}
                  >
                    {data.target_rank}
                  </a>
                </span>
              </div>
              {showJobs && (
                <div className="item">
                  <div>
                    <table>
                      <tbody>
                        <JobRow
                          act={act}
                          title="Special"
                          jobs={[]}
                          targetRank={data.target_rank}
                          custom
                        />
                        <JobRow
                          act={act}
                          title="Command"
                          jobs={data.head_jobs}
                          targetRank={data.target_rank}
                        />
                        <JobRow
                          act={act}
                          title="Cargo"
                          jobs={data.cargo_jobs}
                          targetRank={data.target_rank}
                        />
                        <JobRow
                          act={act}
                          title="Engineering"
                          jobs={data.engineering_jobs}
                          targetRank={data.target_rank}
                        />
                        <JobRow
                          act={act}
                          title="Medical"
                          jobs={data.medical_jobs}
                          targetRank={data.target_rank}
                        />
                        <JobRow
                          act={act}
                          title="Science"
                          jobs={data.science_jobs}
                          targetRank={data.target_rank}
                        />
                        <JobRow
                          act={act}
                          title="Security"
                          jobs={data.security_jobs}
                          targetRank={data.target_rank}
                        />
                        <JobRow
                          act={act}
                          title="Civilian"
                          jobs={data.civilian_jobs}
                          targetRank={data.target_rank}
                          split={6}
                        />
                        {!!data.centcom_access && (
                          <JobRow
                            act={act}
                            title="CentCom"
                            jobs={data.centcom_jobs}
                            targetRank={data.target_rank}
                            split={6}
                          />
                        )}
                      </tbody>
                    </table>
                  </div>
                </div>
              )}

              {data.centcom_access ? (
                <>
                  <div className="item">
                    <h2>Central Command</h2>
                  </div>
                  <div className="item" style={{ width: '100%' }}>
                    {(data.all_centcom_access ?? []).map((access) => (
                      <div className="itemContentWide" key={access.ref}>
                        <ClassicButton
                          selected={!!access.allowed}
                          onClick={() =>
                            act('access', {
                              access_target: access.ref,
                              allowed: access.allowed,
                            })
                          }
                        >
                          {accessSpan(access.desc)}
                        </ClassicButton>
                      </div>
                    ))}
                  </div>
                  <SkinList
                    act={act}
                    skins={data.cent_card_skins}
                    current={data.current_skin}
                  />
                </>
              ) : (
                <>
                  <div className="item">
                    <h2>{data.station_name}</h2>
                  </div>
                  <div className="item" style={{ width: '100%' }}>
                    {(data.regions ?? []).map((region) => (
                      <div
                        key={region.name}
                        style={{
                          float: 'left',
                          width: '175px',
                          minHeight: '250px',
                        }}
                      >
                        <div className="average">
                          <b>{region.name}</b>
                        </div>
                        {region.accesses.map((access) => (
                          <div className="itemContentWide" key={access.ref}>
                            <ClassicButton
                              selected={!!access.allowed}
                              onClick={() =>
                                act('access', {
                                  access_target: access.ref,
                                  allowed: access.allowed,
                                })
                              }
                            >
                              {accessSpan(access.desc)}
                            </ClassicButton>
                          </div>
                        ))}
                        {!region.accesses.length &&
                          '(Blocked by demotion chip)'}
                      </div>
                    ))}
                    <SkinList
                      act={act}
                      skins={data.card_skins}
                      current={data.current_skin}
                    />
                  </div>
                </>
              )}
            </>
          )}
        </>
      )}
    </ClassicWindow>
  );
};

const JobRow = (props: {
  act: (action: string, params?: object) => void;
  jobs: Job[];
  targetRank: string;
  title: string;
  custom?: boolean;
  split?: number;
}) => {
  const { act, jobs, targetRank, title, custom, split } = props;

  const cells: Job[][] = [];
  if (split) {
    for (let i = 0; i < jobs.length; i += split) {
      cells.push(jobs.slice(i, i + split));
    }
  } else {
    cells.push(jobs);
  }

  return (
    <>
      <tr>
        <th>{title}</th>
        <td>
          {!!custom && (
            <ClassicButton
              onClick={() => act('assign', { assign_target: 'Custom' })}
            >
              Custom
            </ClassicButton>
          )}
          {!custom &&
            (jobs.length
              ? jobs.map((job) => (
                  <ClassicButton
                    key={job.job}
                    disabled={targetRank === job.job}
                    onClick={() => act('assign', { assign_target: job.job })}
                  >
                    {job.display_name}
                  </ClassicButton>
                ))
              : '(Blocked by demotion chip)')}
        </td>
      </tr>
      {split &&
        cells.slice(1).map((chunk, index) => (
          <tr key={index}>
            <th></th>
            <td>
              {chunk.map((job) => (
                <ClassicButton
                  key={job.job}
                  disabled={targetRank === job.job}
                  onClick={() => act('assign', { assign_target: job.job })}
                >
                  {job.display_name}
                </ClassicButton>
              ))}
            </td>
          </tr>
        ))}
    </>
  );
};

const SkinList = (props: {
  act: (action: string, params?: object) => void;
  current?: string;
  skins: Skin[];
}) => {
  const { act, current, skins } = props;

  return (
    <div style={{ float: 'left', width: '175px', minHeight: '250px' }}>
      <div className="average">
        <b>Card Skin</b>
      </div>
      {skins.map((skin) => (
        <div className="itemContentWide" key={skin.skin}>
          <ClassicButton
            selected={current === skin.skin}
            onClick={() => act('skin', { skin_target: skin.skin })}
          >
            {skin.display_name}
          </ClassicButton>
        </div>
      ))}
    </div>
  );
};
