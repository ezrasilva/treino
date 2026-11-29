import { RateLimiter } from "./limits";
import { Store } from "./store";
import { lazyDb } from "./db";

/** Instâncias da produção (criadas na primeira chamada de cada função). */
let store: Store | null = null;
export const getStore = () => (store ??= new Store(lazyDb()));
export const limiter = new RateLimiter(60, 60_000);
