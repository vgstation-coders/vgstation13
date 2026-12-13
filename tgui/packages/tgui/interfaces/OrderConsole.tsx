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

type Command = {
  [key: string]: string | number;
};

type Request = {
  command1: Command;
  ordernum: number;
  supply_type: string;
};

type Order = {
  orderedby: string;
  ordernum: number;
  supply_type: string;
};

type Data = CargoData & {
  orders: Order[];
  requests: Request[];
};

export const OrderConsole = () => {
  const { act, data } = useBackend<Data>();

  return (
    <ClassicWindow width={600} height={730} scrollable>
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
      <PackInformation info={data.supply_pack_info} />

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
                  {request.ordernum} - {request.supply_type}
                  <ClassicButton
                    onClick={() => runCommand(act, request.command1)}
                  >
                    CANCEL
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
                </div>
              ))}
              {!data.orders.length && 'No confirmed orders.'}
            </div>
          </div>
        </div>
      </div>
    </ClassicWindow>
  );
};
