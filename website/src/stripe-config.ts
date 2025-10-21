export interface StripeProduct {
  priceId: string;
  name: string;
  description: string;
  price: number;
  currency: string;
  mode: 'payment' | 'subscription';
}

export const stripeProducts: StripeProduct[] = [
  {
    priceId: 'price_1SKYUnCvESaHz21wtnusY7OF',
    name: 'Zaplr macOS Application',
    description: 'Ditch the mouse and browse your mac at the speed of thought.',
    price: 19.99,
    currency: 'EUR',
    mode: 'payment',
  },
];

export function getProductByPriceId(priceId: string): StripeProduct | undefined {
  return stripeProducts.find(product => product.priceId === priceId);
}