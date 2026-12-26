import { useBackend } from '../backend';
import { ClassicButton, ClassicWindow } from '../layouts';

type Category = {
  category: string;
};

type Product = {
  category: string;
  flashed: number;
  marketforces: number;
  name: string;
  price: number;
};

type Data = {
  categories: Category[];
  credsheld: number;
  databank: Product[];
  pastbusiness: string | number;
  pastdiscount: string | number;
  reservediscount: number;
  selectedCategory: string;
  shoaldiscount: number;
  shoalmoney: number;
  shoalreserve: number;
};

export const TradeWindow = () => {
  const { act, data } = useBackend<Data>();
  const {
    categories,
    credsheld,
    databank,
    pastbusiness,
    pastdiscount,
    reservediscount,
    selectedCategory,
    shoaldiscount,
    shoalmoney,
    shoalreserve,
  } = data;

  return (
    <ClassicWindow width={520} height={460} scrollable>
      <div className="item">
        <div className="itemLabel">Credits on table:</div>
        <div className="itemContent">{credsheld}</div>
        <div className="itemLabel">Credits in Shoal fund:</div>
        <div className="itemContentSmall">
          {shoalmoney} ({shoaldiscount}% price)
        </div>
        <div className="itemContentSmall">
          <ClassicButton icon="arrowthick-1-s" onClick={() => act('deposit')}>
            Deposit to Account
          </ClassicButton>
        </div>
        <div className="itemLabel">Past business:</div>
        {pastbusiness === 'Admin' ? (
          <>
            <div className="itemContentSmall">
              {pastbusiness} ({pastdiscount}% price)
            </div>
            <div className="itemContentSmall">
              <ClassicButton
                className="yellowButton"
                onClick={() => act('additem')}
              >
                Admin: Add New
              </ClassicButton>
            </div>
          </>
        ) : (
          <div className="itemContent">
            {pastbusiness} ({pastdiscount}% price)
          </div>
        )}
        <div className="itemLabel">Credits in reserves:</div>
        <div className="itemContent">
          {shoalreserve} ({reservediscount}% price)
        </div>
      </div>
      {categories.map((category) => (
        <div className="itemContentSmall" key={category.category}>
          <ClassicButton
            icon="folder-collapsed"
            selected={category.category === selectedCategory}
            onClick={() => act('category', { category: category.category })}
          >
            {category.category}
          </ClassicButton>
        </div>
      ))}
      <div className="item">&nbsp;</div>
      <div className="statusDisplay">
        {databank
          .filter((product) => product.category === selectedCategory)
          .map((product) => (
            <div className="item" key={product.name}>
              <ClassicButton
                icon="cart"
                onClick={() => act('product', { product: product.name })}
              >
                {product.name}
              </ClassicButton>{' '}
              {product.price} credits ({product.marketforces}% market)
              {!!product.flashed && (
                <div className="average">(-30% Flash Sale!)</div>
              )}
            </div>
          ))}
      </div>
    </ClassicWindow>
  );
};
