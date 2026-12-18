import { decodeHtmlEntities } from 'tgui-core/string';

import { useBackend } from '../backend';
import { ClassicButton, ClassicDisplayBar, ClassicWindow } from '../layouts';

type Occupant = {
  health: number;
  isViableSubject: number;
  maxHealth: number;
  minHealth: number;
  name: string;
  radiationLevel: number;
  stat: number;
  structuralEnzymes: string;
  uniqueEnzymes: string;
  uniqueIdentity: string;
};

type Buffer = {
  data?: string | null;
  label?: string | null;
  owner?: string | null;
  ue?: number | null;
};

type BlockLabel = {
  color: string;
  name: string;
};

type Data = {
  beakerLabel?: string | null;
  beakerVolume: number;
  block_labels: BlockLabel[];
  buffers: Buffer[];
  disk: Buffer;
  dnaBlockSize: number;
  hasDisk: number;
  hasOccupant: number;
  irradiating: number;
  isBeakerLoaded: number;
  isDiskProtected: number;
  isInjectorReady: number;
  locked: number;
  occupant: Occupant;
  radiationDuration: number;
  radiationIntensity: number;
  selectedMenuKey?: string | null;
  selectedSEBlock: number;
  selectedSESubBlock: number;
  selectedUIBlock: number;
  selectedUISubBlock: number;
  selectedUITarget: number;
  selectedUITargetHex: string;
};

type Act = (action: string, params?: object) => void;

const round = (value: number) => Math.round(value);

const DnaBlocks = (props: {
  act: Act;
  blockLabels: BlockLabel[];
  blockSize: number;
  dnaString?: string;
  paramKey: 'ui' | 'se';
  selectedBlock: number;
  selectedSubBlock: number;
}) => {
  const {
    act,
    blockLabels,
    blockSize,
    dnaString,
    paramKey,
    selectedBlock,
    selectedSubBlock,
  } = props;

  if (!dnaString) {
    return (
      <div className="notice">
        Please place a valid subject into the DNA modifier.
      </div>
    );
  }

  const blocks: { block: number; chars: string[] }[] = [];
  const chars = dnaString.split('');
  chars.forEach((char, index) => {
    if (index % blockSize === 0) {
      blocks.push({ block: blocks.length + 1, chars: [] });
    }
    blocks[blocks.length - 1].chars.push(char);
  });

  return (
    <>
      {blocks.map((block) => (
        <div className="dnaBlock" key={block.block}>
          {paramKey === 'se' ? (
            <div
              className="link linkActive dnaBlockNumber"
              title={decodeHtmlEntities(
                blockLabels[block.block - 1]?.name ?? '',
              )}
              style={{
                background: blockLabels[block.block - 1]?.color,
              }}
              onClick={() =>
                act('changeBlockLabel', { changeBlockLabel: block.block })
              }
            >
              {block.block}
            </div>
          ) : (
            <div className="link dnaBlockNumber">{block.block}</div>
          )}
          {block.chars.map((char, subIndex) => {
            const subBlock = subIndex + 1;
            const selected =
              block.block === selectedBlock && subBlock === selectedSubBlock;
            return (
              <div
                key={subIndex}
                className={`link ${selected ? 'selected' : 'linkActive'} dnaSubBlock`}
                onClick={() =>
                  act(paramKey === 'ui' ? 'selectUIBlock' : 'selectSEBlock', {
                    [paramKey === 'ui' ? 'selectUIBlock' : 'selectSEBlock']:
                      block.block,
                    [paramKey === 'ui'
                      ? 'selectUISubblock'
                      : 'selectSESubblock']: subBlock,
                  })
                }
              >
                {char}
              </div>
            );
          })}
        </div>
      ))}
      <div className="clearBoth" />
    </>
  );
};

export const DnaModifier = () => {
  const { act, data } = useBackend<Data>();
  const {
    beakerLabel,
    beakerVolume,
    block_labels,
    buffers,
    disk,
    dnaBlockSize,
    hasDisk,
    hasOccupant,
    irradiating,
    isBeakerLoaded,
    isDiskProtected,
    isInjectorReady,
    locked,
    occupant,
    radiationDuration,
    radiationIntensity,
    selectedMenuKey,
    selectedSEBlock,
    selectedSESubBlock,
    selectedUIBlock,
    selectedUISubBlock,
    selectedUITarget,
    selectedUITargetHex,
  } = data;

  return (
    <ClassicWindow width={660} height={700} scrollable>
      <h3>Status</h3>

      <div className="statusDisplay">
        {!hasOccupant ? (
          <div className="line">Cell Unoccupied</div>
        ) : (
          <>
            <div className="line">
              {occupant.name}&nbsp;=&gt;&nbsp;
              {occupant.stat === 0 ? (
                <span className="good">Conscious</span>
              ) : occupant.stat === 1 ? (
                <span className="average">Unconscious</span>
              ) : (
                <span className="bad">DEAD</span>
              )}
            </div>

            {!occupant.isViableSubject ||
            !occupant.uniqueIdentity ||
            !occupant.structuralEnzymes ? (
              <div className="notice">
                The occupant&apos;s DNA structure is ruined beyond recognition,
                please insert a subject with an intact DNA structure.
              </div>
            ) : occupant.stat < 2 ? (
              <>
                <div className="line">
                  <div className="statusLabel">Health:</div>
                  {occupant.health >= 0 ? (
                    <ClassicDisplayBar
                      value={occupant.health}
                      min={0}
                      max={occupant.maxHealth}
                      color="good"
                    />
                  ) : (
                    <ClassicDisplayBar
                      value={occupant.health}
                      min={0}
                      max={occupant.minHealth}
                      color="average alignRight"
                    />
                  )}
                  <div className="statusValue">{round(occupant.health)}</div>
                </div>

                <div className="line">
                  <div className="statusLabel">Radiation:</div>
                  <ClassicDisplayBar
                    value={occupant.radiationLevel}
                    min={0}
                    max={100}
                    color="average"
                  />
                  <div className="statusValue">
                    {round(occupant.radiationLevel)}
                  </div>
                </div>

                <div className="line">
                  <div className="statusLabel">Unique Enzymes:</div>
                  <div className="statusValue">
                    {occupant.uniqueEnzymes ? (
                      occupant.uniqueEnzymes
                    ) : (
                      <span className="bad">Unknown</span>
                    )}
                  </div>
                </div>
              </>
            ) : null}
          </>
        )}
        <div className="clearBoth" />
      </div>

      <h3>Operations</h3>
      <div className="item">
        <ClassicButton
          icon="link"
          selected={selectedMenuKey === 'ui' || !selectedMenuKey}
          onClick={() => act('selectMenuKey', { selectMenuKey: 'ui' })}
        >
          Modify U.I.
        </ClassicButton>
        <ClassicButton
          icon="link"
          selected={selectedMenuKey === 'se'}
          onClick={() => act('selectMenuKey', { selectMenuKey: 'se' })}
        >
          Modify S.E.
        </ClassicButton>
        <ClassicButton
          icon="disk"
          selected={selectedMenuKey === 'buffer'}
          onClick={() => act('selectMenuKey', { selectMenuKey: 'buffer' })}
        >
          Transfer Buffers
        </ClassicButton>
        <ClassicButton
          icon="plusthick"
          selected={selectedMenuKey === 'rejuvenators'}
          onClick={() =>
            act('selectMenuKey', { selectMenuKey: 'rejuvenators' })
          }
        >
          Rejuvenators
        </ClassicButton>
      </div>

      <div className="item">&nbsp;</div>

      {(!selectedMenuKey || selectedMenuKey === 'ui') && (
        <>
          <h3>Modify Unique Identifier</h3>
          <DnaBlocks
            act={act}
            blockLabels={block_labels}
            blockSize={dnaBlockSize}
            dnaString={occupant.uniqueIdentity}
            paramKey="ui"
            selectedBlock={selectedUIBlock}
            selectedSubBlock={selectedUISubBlock}
          />
          <div className="item">
            <div className="itemLabelNarrow">Target:</div>
            <div className="itemContentWide">
              <ClassicButton
                disabled={selectedUITarget <= 0}
                onClick={() => act('changeUITarget', { changeUITarget: 0 })}
              >
                -
              </ClassicButton>
              <div className="statusValue">
                &nbsp;{selectedUITargetHex}&nbsp;
              </div>
              <ClassicButton
                disabled={selectedUITarget >= 15}
                onClick={() => act('changeUITarget', { changeUITarget: 1 })}
              >
                +
              </ClassicButton>
            </div>
          </div>
          <div className="item">
            <div className="itemContentWide">
              <ClassicButton
                icon="radiation"
                disabled={!occupant.isViableSubject}
                onClick={() => act('pulseUIRadiation')}
              >
                Irradiate Block
              </ClassicButton>
            </div>
          </div>
        </>
      )}

      {selectedMenuKey === 'se' && (
        <>
          <h3>Modify Structural Enzymes</h3>
          <DnaBlocks
            act={act}
            blockLabels={block_labels}
            blockSize={dnaBlockSize}
            dnaString={occupant.structuralEnzymes}
            paramKey="se"
            selectedBlock={selectedSEBlock}
            selectedSubBlock={selectedSESubBlock}
          />
          <div className="item">
            <div className="itemContentWide">
              <ClassicButton
                icon="radiation"
                disabled={!occupant.isViableSubject}
                onClick={() => act('pulseSERadiation')}
              >
                Irradiate Block
              </ClassicButton>
            </div>
          </div>
          {!hasDisk ? (
            <div className="item">
              <span className="highlight">Label auto-backup: </span>{' '}
              <span className="average">DISABLED - No disk!</span>
            </div>
          ) : isDiskProtected ? (
            <div className="item">
              <span className="highlight">Label auto-backup: </span>{' '}
              <span className="average">DISABLED - Disk is read-only!</span>
            </div>
          ) : null}
        </>
      )}

      {selectedMenuKey === 'buffer' && (
        <>
          <h3>Transfer Buffers</h3>
          {buffers.map((buffer, index) => (
            <BufferGroup
              key={index}
              act={act}
              buffer={buffer}
              bufferId={index + 1}
              data={data}
            />
          ))}
          <h4>Data Disk</h4>
          <div className="itemGroup">
            {!hasDisk ? (
              <div className="item">
                <div className="itemContentWide">
                  <span className="highlight">No disk inserted.</span>
                </div>
              </div>
            ) : (
              <>
                {disk.data ? (
                  <>
                    <div className="item">
                      <div className="itemLabelNarrow">Label:</div>
                      <div className="itemContentWide">
                        {disk.label
                          ? decodeHtmlEntities(disk.label)
                          : 'No Label'}
                      </div>
                    </div>
                    <div className="item">
                      <div className="itemLabelNarrow">Subject:</div>
                      <div className="itemContentWide">
                        {disk.owner ? (
                          disk.owner
                        ) : (
                          <span className="average">Unknown</span>
                        )}
                      </div>
                    </div>
                    <div className="item">
                      <div className="itemLabelNarrow">Stored Data:</div>
                      <div className="itemContentWide">
                        {disk.data === 'ui'
                          ? 'Unique Identifiers'
                          : 'Structural Enzymes'}
                        {disk.ue ? ' + Unique Enzymes' : ''}
                      </div>
                    </div>
                  </>
                ) : (
                  <div className="item">
                    <div className="itemContentWide">
                      <span className="average">No DNA stored in disk.</span>
                    </div>
                  </div>
                )}
                <div className="itemLabelNarrow">Copy SE labels:</div>
                <div className="itemContentWide">
                  <ClassicButton
                    icon="arrowthickstop-1-s"
                    onClick={() => act('copyLabelsToDisk')}
                  >
                    Copy to Disk
                  </ClassicButton>
                  <ClassicButton
                    icon="arrowthickstop-1-n"
                    onClick={() => act('copyLabelsFromDisk')}
                  >
                    Copy from Disk
                  </ClassicButton>
                </div>
              </>
            )}
            <div className="item">
              <div className="itemLabelNarrow">Options:</div>
              <div className="itemContentWide">
                <ClassicButton
                  icon="trash"
                  disabled={!hasDisk || !disk.data}
                  onClick={() =>
                    act('bufferOption', { bufferOption: 'wipeDisk' })
                  }
                >
                  Wipe Disk
                </ClassicButton>
                <ClassicButton
                  icon="eject"
                  disabled={!hasDisk}
                  onClick={() =>
                    act('bufferOption', { bufferOption: 'ejectDisk' })
                  }
                >
                  Eject Disk
                </ClassicButton>
              </div>
            </div>
          </div>
        </>
      )}

      {selectedMenuKey === 'rejuvenators' && (
        <>
          <h3>Rejuvenators</h3>
          <div className="item">
            <div className="itemLabelNarrow">Inject:</div>
            <div className="itemContentWide">
              {[5, 10, 20, 30, 50].map((amount) => (
                <ClassicButton
                  key={amount}
                  icon="pencil"
                  disabled={!hasOccupant || !beakerVolume}
                  onClick={() =>
                    act('injectRejuvenators', {
                      injectRejuvenators: amount,
                    })
                  }
                >
                  {amount}
                </ClassicButton>
              ))}
            </div>
          </div>
          <div className="item">&nbsp;</div>
          <div className="item">
            <div className="itemLabelNarrow">Beaker:</div>
            <div className="itemContentWide" style={{ width: '40%' }}>
              {isBeakerLoaded ? (
                <>
                  {beakerLabel ? (
                    decodeHtmlEntities(beakerLabel)
                  ) : (
                    <span className="average">No label</span>
                  )}
                  <br />
                  {beakerVolume ? (
                    <span className="highlight">
                      {beakerVolume} units remaining
                    </span>
                  ) : (
                    <span className="bad">Beaker is empty</span>
                  )}
                  <br />
                </>
              ) : (
                <span className="average">
                  <i>No beaker loaded</i>
                </span>
              )}
            </div>
            <div className="itemContentWide" style={{ width: '26%' }}>
              <ClassicButton
                icon="eject"
                disabled={!isBeakerLoaded}
                onClick={() => act('ejectBeaker')}
              >
                Eject Beaker
              </ClassicButton>
            </div>
          </div>
        </>
      )}

      <div className="item">&nbsp;</div>

      {(!selectedMenuKey ||
        selectedMenuKey === 'ui' ||
        selectedMenuKey === 'se') && (
        <>
          <h3>Radiation Emitter Settings</h3>
          <div className="item">
            <div className="itemLabelNarrow">Intensity:</div>
            <div className="itemContentWide">
              <ClassicButton
                disabled={radiationIntensity <= 1}
                onClick={() =>
                  act('radiationIntensity', { radiationIntensity: 0 })
                }
              >
                -
              </ClassicButton>
              <div className="statusValue">
                &nbsp;{radiationIntensity}&nbsp;
              </div>
              <ClassicButton
                disabled={radiationIntensity >= 10}
                onClick={() =>
                  act('radiationIntensity', { radiationIntensity: 1 })
                }
              >
                +
              </ClassicButton>
            </div>
          </div>
          <div className="item">
            <div className="itemLabelNarrow">Duration:</div>
            <div className="itemContentWide">
              <ClassicButton
                disabled={radiationDuration <= 2}
                onClick={() =>
                  act('radiationDuration', { radiationDuration: 0 })
                }
              >
                -
              </ClassicButton>
              <div className="statusValue">&nbsp;{radiationDuration}&nbsp;</div>
              <ClassicButton
                disabled={radiationDuration >= 20}
                onClick={() =>
                  act('radiationDuration', { radiationDuration: 1 })
                }
              >
                +
              </ClassicButton>
            </div>
          </div>
          <div className="item">
            <div className="itemLabelNarrow">&nbsp;</div>
            <div className="itemContentWide">
              <ClassicButton
                icon="radiation"
                disabled={!hasOccupant}
                onClick={() => act('pulseRadiation')}
              >
                Pulse Radiation
              </ClassicButton>
            </div>
          </div>
        </>
      )}

      <div className="item">&nbsp;</div>
      <hr />
      <div className="item">
        <div className="itemLabelNarrow">Occupant:</div>
        <div className="itemContentWide">
          <ClassicButton
            icon="eject"
            disabled={!!locked || !hasOccupant || !!irradiating}
            onClick={() => act('ejectOccupant')}
          >
            Eject Occupant
          </ClassicButton>
        </div>
      </div>
      <div className="item">
        <div className="itemLabelNarrow">Door Lock:</div>
        <div className="itemContentWide">
          <ClassicButton
            icon="locked"
            selected={!!locked}
            disabled={!locked && !hasOccupant}
            onClick={() => act('toggleLock')}
          >
            Engaged
          </ClassicButton>
          <ClassicButton
            icon="unlocked"
            selected={!locked}
            disabled={!!locked && !!irradiating}
            onClick={() => act('toggleLock')}
          >
            Disengaged
          </ClassicButton>
        </div>
      </div>

      {!!irradiating && (
        <div className="mask">
          <div className="maskContent">
            <h1>Irradiating Subject</h1>
            <h3>For {irradiating} seconds.</h3>
          </div>
        </div>
      )}
    </ClassicWindow>
  );
};

const BufferGroup = (props: {
  act: Act;
  buffer: Buffer;
  bufferId: number;
  data: Data;
}) => {
  const { act, buffer, bufferId, data } = props;
  const { hasDisk, hasOccupant, isInjectorReady } = data;

  return (
    <>
      <h4>Buffer {bufferId}</h4>
      <div className="itemGroup">
        <div className="item">
          <div className="itemLabelNarrow">Load Data:</div>
          <div className="itemContentWide">
            <ClassicButton
              icon="link"
              disabled={!hasOccupant}
              onClick={() =>
                act('bufferOption', {
                  bufferOption: 'saveUI',
                  bufferId,
                })
              }
            >
              Subject U.I.
            </ClassicButton>
            <ClassicButton
              icon="link"
              disabled={!hasOccupant}
              onClick={() =>
                act('bufferOption', {
                  bufferOption: 'saveUIAndUE',
                  bufferId,
                })
              }
            >
              Subject U.I. + U.E.
            </ClassicButton>
            <ClassicButton
              icon="link"
              disabled={!hasOccupant}
              onClick={() =>
                act('bufferOption', {
                  bufferOption: 'saveSE',
                  bufferId,
                })
              }
            >
              Subject S.E.
            </ClassicButton>
            <ClassicButton
              icon="disk"
              disabled={!hasDisk || !data.disk.data}
              onClick={() =>
                act('bufferOption', {
                  bufferOption: 'loadDisk',
                  bufferId,
                })
              }
            >
              From Disk
            </ClassicButton>
          </div>
        </div>
        {buffer.data ? (
          <>
            <div className="item">
              <div className="itemLabelNarrow">Label:</div>
              <div className="itemContentWide">
                <ClassicButton
                  icon="document-b"
                  onClick={() =>
                    act('bufferOption', {
                      bufferOption: 'changeLabel',
                      bufferId,
                    })
                  }
                >
                  {decodeHtmlEntities(buffer.label ?? '')}
                </ClassicButton>
              </div>
            </div>
            <div className="item">
              <div className="itemLabelNarrow">Subject:</div>
              <div className="itemContentWide">
                {buffer.owner ? (
                  buffer.owner
                ) : (
                  <span className="average">Unknown</span>
                )}
              </div>
            </div>
            <div className="item">
              <div className="itemLabelNarrow">Stored Data:</div>
              <div className="itemContentWide">
                {buffer.data === 'ui'
                  ? 'Unique Identifiers'
                  : 'Structural Enzymes'}
                {buffer.ue ? ' + Unique Enzymes' : ''}
              </div>
            </div>
          </>
        ) : (
          <div className="item">
            <div className="itemContentWide">
              <span className="highlight">This buffer is empty.</span>
            </div>
          </div>
        )}
        <div className="item">
          <div className="itemLabelNarrow">Options:</div>
          <div className="itemContentWide">
            <ClassicButton
              icon="trash"
              disabled={!buffer.data}
              onClick={() =>
                act('bufferOption', {
                  bufferOption: 'clear',
                  bufferId,
                })
              }
            >
              Clear
            </ClassicButton>
            <ClassicButton
              icon={isInjectorReady ? 'pencil' : 'clock'}
              disabled={!isInjectorReady || !buffer.data}
              onClick={() =>
                act('bufferOption', {
                  bufferOption: 'createInjector',
                  bufferId,
                })
              }
            >
              Injector
            </ClassicButton>
            <ClassicButton
              icon={isInjectorReady ? 'pencil' : 'clock'}
              disabled={!isInjectorReady || !buffer.data}
              onClick={() =>
                act('bufferOption', {
                  bufferOption: 'createInjector',
                  bufferId,
                  createBlockInjector: 1,
                })
              }
            >
              Block Injector
            </ClassicButton>
            <ClassicButton
              icon="radiation"
              disabled={!hasOccupant || !buffer.data}
              onClick={() =>
                act('bufferOption', {
                  bufferOption: 'transfer',
                  bufferId,
                })
              }
            >
              Transfer
            </ClassicButton>
            <ClassicButton
              icon="disk"
              disabled={!buffer.data || !hasDisk}
              onClick={() =>
                act('bufferOption', {
                  bufferOption: 'saveDisk',
                  bufferId,
                })
              }
            >
              Save To Disk
            </ClassicButton>
          </div>
        </div>
      </div>
    </>
  );
};
