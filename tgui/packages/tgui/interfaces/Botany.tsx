import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type GeneTag = {
  tag: string;
};

type Data = {
  activity: number;
  disk: number;
  geneTags?: GeneTag[];
  hasGenetics?: number;
  kind: string;
  loaded: string | number;
  locus?: string;
  mode: number;
  sourceName?: string;
  times_to_splice: number;
};

export const Botany = () => {
  const { act, data } = useBackend<Data>();
  const {
    activity,
    disk,
    geneTags,
    hasGenetics,
    kind,
    loaded,
    locus,
    mode,
    sourceName,
    times_to_splice,
  } = data;

  return (
    <ClassicWindow width={470} height={450} scrollable>
      {activity ? (
        'Scanning...'
      ) : (
        <>
          {kind === 'editor' && (
            <>
              <h3>Buffered Genetic Data</h3>
              {disk ? (
                <div className="item">
                  <div className="itemLabel">Source:</div>
                  <div className="itemContent">{sourceName}</div>
                  <div className="itemLabel">Locus:</div>
                  <div className="itemContent">{locus}</div>
                  <ClassicButton
                    icon="circle-arrow-e"
                    onClick={() => act('eject_disk')}
                  >
                    Eject Disk
                  </ClassicButton>
                </div>
              ) : (
                <div className="notice">No disk loaded.</div>
              )}
              <h3>Loaded Material</h3>
              {loaded ? (
                <>
                  <div className="item">
                    <div className="itemLabel">Target:</div>
                    <div className="itemContent">{loaded}</div>
                    <ClassicButton
                      icon="gear"
                      onClick={() => act('apply_gene')}
                    >
                      Apply Gene Mods
                    </ClassicButton>
                    <ClassicButton
                      icon="circle-arrow-e"
                      onClick={() => act('eject_packet')}
                    >
                      Eject Target
                    </ClassicButton>
                  </div>
                  <br />
                  <div className="item">
                    <div className="itemLabel" style={{ width: '36%' }}>
                      Payload Delivery Method:
                    </div>
                    <div className="itemContentSmall">
                      {mode === 1 ? (
                        <ClassicButton
                          icon="shuffle"
                          onClick={() => act('toggle_mode')}
                        >
                          SPLICE
                        </ClassicButton>
                      ) : (
                        <ClassicButton
                          icon="arrowstop-1-s"
                          onClick={() => act('toggle_mode')}
                        >
                          PURGE
                        </ClassicButton>
                      )}
                    </div>
                  </div>
                  {mode === 1 && (
                    <>
                      <br />
                      <div className="item">
                        <div className="itemLabel">Multi-Splice:</div>
                        <div className="itemContent">
                          <ClassicButton
                            onClick={() => act('change_splice_amount')}
                          >
                            {times_to_splice}
                          </ClassicButton>
                        </div>
                      </div>
                    </>
                  )}
                </>
              ) : (
                <div className="notice">No target seed packet loaded</div>
              )}
            </>
          )}

          {kind === 'extractor' && (
            <>
              <h3>Buffered Genetic Data</h3>
              {hasGenetics ? (
                <>
                  <div className="item">
                    <div className="itemLabel">Source:</div>
                    <div className="itemContent">{sourceName}</div>
                  </div>
                  {disk ? (
                    <>
                      {(geneTags ?? []).map((gene) => (
                        <div className="item" key={gene.tag}>
                          <div className="itemLabel">{gene.tag}</div>
                          <div className="itemContent">
                            <ClassicButton
                              icon="circle-arrow-s"
                              onClick={() =>
                                act('get_gene', { get_gene: gene.tag })
                              }
                            >
                              Extract
                            </ClassicButton>
                          </div>
                        </div>
                      ))}
                      {!geneTags?.length && (
                        <div className="notice">
                          Data error. Genetic record corrupt.
                        </div>
                      )}
                      <br />
                      <div className="item">
                        <ClassicButton
                          icon="circle-arrow-e"
                          onClick={() => act('eject_disk')}
                        >
                          Eject Loaded Disk
                        </ClassicButton>
                        <ClassicButton
                          icon="gear"
                          onClick={() => act('clear_buffer')}
                        >
                          Clear Genetic Buffer
                        </ClassicButton>
                      </div>
                    </>
                  ) : (
                    <div className="notice">No disk inserted.</div>
                  )}
                </>
              ) : (
                <>
                  <div className="notice">No data buffered.</div>
                  {disk ? (
                    <>
                      <br />
                      <div className="item">
                        <ClassicButton
                          icon="circle-arrow-e"
                          onClick={() => act('eject_disk')}
                        >
                          Eject Loaded Disk
                        </ClassicButton>
                      </div>
                    </>
                  ) : (
                    <div className="notice">No disk inserted.</div>
                  )}
                </>
              )}
              <h3>Loaded Material</h3>
              {loaded ? (
                <div className="item">
                  <div className="itemLabel">Packet loaded:</div>
                  <div className="itemContent">{loaded}</div>
                  <div className="item">
                    <ClassicButton
                      icon="gear"
                      onClick={() => act('scan_genome')}
                    >
                      Process Genome
                    </ClassicButton>
                    <ClassicButton
                      icon="circle-arrow-e"
                      onClick={() => act('eject_packet')}
                    >
                      Eject Packet
                    </ClassicButton>
                  </div>
                </div>
              ) : (
                <div className="notice">No seeds loaded.</div>
              )}
            </>
          )}
        </>
      )}
    </ClassicWindow>
  );
};
