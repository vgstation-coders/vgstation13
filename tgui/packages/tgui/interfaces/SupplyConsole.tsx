import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';
import {
  Act,
  CargoData,
  CategoryList,
  PackBrowser,
  PackInformation,
  runCommand,
} from './CargoWidgets';

type Request = {
  authorized_name: string;
  command1: Command;
  command2: Command;
  comment: string;
  orderedby: string;
  ordernum: number;
  supply_type: string;
};

type Command = {
  [key: string]: string | number;
};

type Order = {
  authorized_name: string;
  orderedby: string;
  ordernum: number;
  supply_type: string;
};

type CentcommOrder = {
  extra?: string;
  fulfilled?: string;
  id: number;
  name: string;
  requested: string;
  to: string;
  worth: string;
};

type Forward = {
  mm: number;
  name: string;
  origin_sender_name: string;
  origin_station_name: string;
  ss: number;
  stamped: string;
  weighed: string;
  worth: string;
};

type Data = CargoData & {
  are_forwards: number;
  at_station: number;
  centcomm_orders: CentcommOrder[];
  forwards: Forward[];
  forwarding: number;
  hacked: number;
  moving: number;
  orders: Order[];
  printccrequests: number;
  printordermanifests: number;
  printshuttlemanifests: number;
  requests: Request[];
  requisition: number;
  restriction: number;
  screen: number;
  show_permissions: number;
  shuttle_bad_status: number;
  supply_shuttle_timer: string;
};

export const SupplyConsole = () => {
  const { act, data } = useBackend<Data>();

  return (
    <ClassicWindow width={600} height={800} scrollable>
      <div style={{ marginTop: '3px' }}>
        <span className="line" style={{ width: '100%', float: 'right' }}>
          {!!data.hacked && (
            <span className="bad" style={{ float: 'left' }}>
              <b>ACCESS OVERRIDDEN</b>
            </span>
          )}
          <span style={{ float: 'right' }}>
            {!data.forwarding ? (
              <ClassicButton
                icon="circle-triangle-e"
                onClick={() => act('forward')}
              >
                Enable Crate Forwarding
              </ClassicButton>
            ) : (
              <ClassicButton
                icon="circle-triangle-w"
                onClick={() => act('forward')}
              >
                Disable Crate Fowarding
              </ClassicButton>
            )}
            <ClassicButton
              icon="key"
              selected={!!data.show_permissions}
              onClick={() => act('permissions')}
            >
              Permissions
            </ClassicButton>
            {!data.moving && !data.at_station ? (
              <ClassicButton
                icon="circle-triangle-e"
                disabled={!!data.shuttle_bad_status}
                onClick={() => act('send')}
              >
                Call Shuttle
              </ClassicButton>
            ) : !data.moving && data.at_station ? (
              <ClassicButton
                icon="circle-triangle-w"
                disabled={!!data.shuttle_bad_status}
                onClick={() => act('send')}
              >
                Return Shuttle
              </ClassicButton>
            ) : (
              <ClassicButton icon="clock" disabled>
                TTA: {data.supply_shuttle_timer}
              </ClassicButton>
            )}
          </span>
        </span>
      </div>
      <div
        className="item"
        style={{ float: 'left', width: '100%', marginBottom: 0 }}
      >
        <span className="itemLabel" style={{ width: '26%' }}>
          Account Name:
        </span>
        <span className="itemContent">
          {data.authorized_name !== ''
            ? `${data.name_of_source_account} as ${data.authorized_name}`
            : data.name_of_source_account}
        </span>
      </div>
      <div className="item" style={{ width: '100%', marginBottom: '3px' }}>
        <span className="itemLabel" style={{ width: '26%' }}>
          Account Funds:
        </span>
        <span className="itemContent">{data.money}</span>
      </div>
      {!!data.show_permissions ? (
        <>
          <br />
          <div className="itemLabel" style={{ width: '94%' }}>
            Permissions Panel
            <div className="item">
              <div className="itemContentWide" style={{ width: '94%' }}>
                <div className="statusDisplay">
                  <div className="line" style={{ marginBottom: '3px' }}>
                    <span className="itemLabel" style={{ width: '29%' }}>
                      Order Approval:
                    </span>
                    <span className="itemContent">
                      <ClassicButton
                        selected={!data.restriction}
                        onClick={() =>
                          act('access_restriction', { access_restriction: 0 })
                        }
                      >
                        Auto-Approve
                      </ClassicButton>
                      <ClassicButton
                        selected={data.restriction === 1}
                        onClick={() =>
                          act('access_restriction', { access_restriction: 1 })
                        }
                      >
                        Needs Approval
                      </ClassicButton>
                      <ClassicButton
                        selected={data.restriction === 2}
                        onClick={() =>
                          act('access_restriction', { access_restriction: 2 })
                        }
                      >
                        Needs Physical ID
                      </ClassicButton>
                      <ClassicButton
                        selected={data.restriction === 3}
                        onClick={() =>
                          act('access_restriction', { access_restriction: 3 })
                        }
                      >
                        Needs PIN
                      </ClassicButton>
                    </span>
                    <span className="itemLabel" style={{ width: '29%' }}>
                      Cargo Requisitioning:
                    </span>
                    <span className="itemContent">
                      <ClassicButton
                        selected={!data.requisition}
                        onClick={() =>
                          act('requisition_status', { requisition_status: 0 })
                        }
                      >
                        Off
                      </ClassicButton>
                      <ClassicButton
                        selected={data.requisition === 1}
                        onClick={() =>
                          act('requisition_status', { requisition_status: 1 })
                        }
                      >
                        On
                      </ClassicButton>
                    </span>
                    <span className="itemLabel" style={{ width: '29%' }}>
                      Print CC Requests:
                    </span>
                    <span className="itemContent">
                      <ClassicButton
                        selected={!data.printccrequests}
                        onClick={() =>
                          act('access_ccrequests', { access_ccrequests: 0 })
                        }
                      >
                        Off
                      </ClassicButton>
                      <ClassicButton
                        selected={data.printccrequests === 1}
                        onClick={() =>
                          act('access_ccrequests', { access_ccrequests: 1 })
                        }
                      >
                        On
                      </ClassicButton>
                    </span>
                    <span className="itemLabel" style={{ width: '29%' }}>
                      Print Individual Orders:
                    </span>
                    <span className="itemContent">
                      <ClassicButton
                        selected={!data.printordermanifests}
                        onClick={() =>
                          act('access_ordermanifests', {
                            access_ordermanifests: 0,
                          })
                        }
                      >
                        Off
                      </ClassicButton>
                      <ClassicButton
                        selected={data.printordermanifests === 1}
                        onClick={() =>
                          act('access_ordermanifests', {
                            access_ordermanifests: 1,
                          })
                        }
                      >
                        On
                      </ClassicButton>
                    </span>
                    <span className="itemLabel" style={{ width: '29%' }}>
                      Print Shuttle Manifest:
                    </span>
                    <span className="itemContent">
                      <ClassicButton
                        selected={!data.printshuttlemanifests}
                        onClick={() =>
                          act('access_shuttlemanifests', {
                            access_shuttlemanifests: 0,
                          })
                        }
                      >
                        Off
                      </ClassicButton>
                      <ClassicButton
                        selected={data.printshuttlemanifests === 1}
                        onClick={() =>
                          act('access_shuttlemanifests', {
                            access_shuttlemanifests: 1,
                          })
                        }
                      >
                        On
                      </ClassicButton>
                    </span>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </>
      ) : (
        <>
          <table style={{ width: '100%' }}>
            <tbody>
              <tr>
                <td style={{ width: '26%', verticalAlign: 'top' }}>
                  <CategoryList
                    act={act}
                    groups={data.all_supply_groups}
                    selected={data.last_viewed_group}
                  />
                </td>
                <td style={{ width: '74%', verticalAlign: 'top' }}>
                  <PackBrowser act={act} data={data} />
                </td>
              </tr>
            </tbody>
          </table>
        </>
      )}
      <PackInformation info={data.supply_pack_info} />

      <div className="item">
        <span className="itemLabel">Screen:</span>
        <span className="itemContents" style={{ float: 'left' }}>
          <ClassicButton
            icon="gear"
            selected={data.screen === 1}
            onClick={() => act('screen', { screen: 1 })}
          >
            Main
          </ClassicButton>
          <ClassicButton
            icon="gear"
            selected={data.screen === 2}
            onClick={() => act('screen', { screen: 2 })}
          >
            Central Command Requests
          </ClassicButton>
          <ClassicButton
            icon="gear"
            selected={data.screen === 3}
            className={data.are_forwards ? 'linkDanger' : undefined}
            onClick={() => act('screen', { screen: 3 })}
          >
            Cargo Crates to Forward
          </ClassicButton>
        </span>
      </div>

      {data.screen === 1 && <SupplyOrders data={data} act={act} />}
      {data.screen === 2 && <CentcommRequests data={data} act={act} />}
      {data.screen === 3 && <Forwards data={data} />}
    </ClassicWindow>
  );
};

const SupplyOrders = (props: { act: Act; data: Data }) => {
  const { act, data } = props;

  return (
    <div className="item">
      <div className="itemLabel">Supply Orders</div>
      <div className="itemContentWide" style={{ width: '94%' }}>
        <div className="statusDisplay">
          <div
            className="line"
            style={{
              overflowY: 'auto',
              overflowX: 'hidden',
              height: '220px',
            }}
          >
            <u>
              <b>Requests</b>
            </u>
            <br />
            {data.requests.map((request) => (
              <div className="line" key={request.ordernum}>
                {request.ordernum} - {request.supply_type} for{' '}
                {request.orderedby}
                {request.authorized_name !== '' && (
                  <>
                    <br />
                    DEBIT AS: {request.authorized_name}
                  </>
                )}
                <div className="line" style={{ fontStyle: 'italic' }}>
                  {request.comment}
                </div>
                <ClassicButton
                  onClick={() => runCommand(act, request.command1)}
                >
                  APPROVE
                </ClassicButton>{' '}
                <ClassicButton
                  onClick={() => runCommand(act, request.command2)}
                >
                  REJECT
                </ClassicButton>
              </div>
            ))}
            {!data.requests.length && 'No active requests.'}
            <br />
            <br />
            <u>
              <b>Orders</b>
            </u>
            <br />
            {data.orders.map((order) => (
              <div className="line" key={order.ordernum}>
                #{order.ordernum} - {order.supply_type} for {order.orderedby}
                {order.authorized_name !== '' && (
                  <>
                    <br />
                    DEBIT AS: {order.authorized_name}
                  </>
                )}
              </div>
            ))}
            {!data.orders.length && 'No confirmed orders.'}
          </div>
        </div>
      </div>
    </div>
  );
};

const CentcommRequests = (props: { act: Act; data: Data }) => {
  const { act, data } = props;

  return (
    <div className="item">
      <div className="itemLabel">Centcomm Requests</div>
      <div className="itemContentWide" style={{ width: '94%' }}>
        <div className="statusDisplay">
          <div
            className="line"
            style={{
              overflowY: 'auto',
              overflowX: 'hidden',
              height: '220px',
            }}
          >
            <u>
              <b>Requests</b>
            </u>
            <br />
            {data.centcomm_orders.map((order) => (
              <div className="line" key={order.id}>
                <ClassicButton
                  icon="document"
                  className="floatNone"
                  onClick={() => act('printreq', { printreq: order.id })}
                >
                  #{order.id}
                </ClassicButton>
                Requested:
                <br />
                {order.requested}
                <br />
                {!!order.extra && (
                  <>
                    <i>{order.extra}</i>
                    <br />
                  </>
                )}
                Fulfilled:
                <br />
                {!!order.fulfilled && (
                  <>
                    {order.fulfilled}
                    <br />
                  </>
                )}
                for {order.name}: worth {order.worth} to {order.to}
                <hr />
              </div>
            ))}
            {!data.centcomm_orders.length && 'No active requests.'}
            <br />
            <br />
          </div>
        </div>
      </div>
    </div>
  );
};

const Forwards = (props: { data: Data }) => {
  const { data } = props;

  return (
    <div className="item">
      <div className="itemLabel">Cargo Crates to Forward</div>
      <div className="itemContentWide" style={{ width: '94%' }}>
        <div className="statusDisplay">
          <div
            className="line"
            style={{
              overflowY: 'auto',
              overflowX: 'hidden',
              height: '220px',
            }}
          >
            <u>
              <b>Crates</b>
            </u>
            <br />
            {data.forwards.map((forward, index) => (
              <div className="line" key={`${forward.name}-${index}`}>
                {forward.name}
                <br />
                From {forward.origin_station_name}, belonging to{' '}
                {forward.origin_sender_name}.
                <br />
                Worth {forward.worth} on forwarding.
                <br />
                WEIGHED: {forward.weighed}
                <br />
                STAMPED: {forward.stamped}
                <br />
                {forward.mm} minutes and {forward.ss} seconds remaining.
                <br />
                <br />
              </div>
            ))}
            {!data.forwards.length && 'No active forwards.'}
            <br />
            <br />
          </div>
        </div>
      </div>
    </div>
  );
};
