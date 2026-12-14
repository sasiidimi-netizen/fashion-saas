import { useMemo, useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { MessageCircle, Search, Users } from 'lucide-react';
import { api } from '../lib/api';
import { useStore } from '../lib/store';
import { inr, phoneShow, plural, when } from '../lib/format';
import { Button, Empty, LoadingRows, PageHead, Table, Td, Th, ErrorState } from '../components/ui';

interface Cust { phone: string; name: string; orders: number; total_paise: number; last_order: string }

export default function Customers() {
  const { store } = useStore();
  const [q, setQ] = useState('');

  const custQ = useQuery({
    queryKey: ['customers', store?.id], enabled: !!store,
    queryFn: () => api<{ customers: Cust[] }>('GET', `/v1/stores/${store!.id}/lite/customers`),
  });

  const all = custQ.data?.customers ?? [];
  const rows = useMemo(() => {
    const needle = q.trim().toLowerCase();
    return all.filter((c) => !needle || (c.name ?? '').toLowerCase().includes(needle) || c.phone.includes(needle));
  }, [all, q]);
  const spent = all.reduce((a, c) => a + c.total_paise, 0);
  const repeat = all.filter((c) => c.orders > 1).length;

  return (
    <div className="fade-up">
      <PageHead
        title="Customers"
        subtitle={custQ.data ? `${plural(all.length, 'buyer')} · ${repeat} came back · ${inr(spent)} counted` : custQ.isError ? 'Could not load' : 'Loading…'}
      />

      <div className="mb-3 flex items-center gap-2">
        <div className="flex h-9 w-[300px] items-center gap-2 rounded-btn bg-white px-3 ring-1 ring-inset ring-line focus-within:ring-2 focus-within:ring-ink">
          <Search size={15} className="text-mut" />
          <input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Name or phone" className="w-full bg-transparent text-sm focus:outline-none" />
        </div>
        <span className="ml-auto text-xs text-ink2">{rows.length === all.length ? plural(all.length, 'buyer') : `${rows.length} of ${all.length}`}</span>
      </div>

      {custQ.isLoading ? (
        <div className="rounded-card bg-surface ring-1 ring-line"><LoadingRows rows={6} /></div>
      ) : custQ.isError ? (
        <div className="rounded-card bg-surface ring-1 ring-line">
          <ErrorState title="Customers did not load" body="The shop did not answer. Nothing is lost." onRetry={() => void custQ.refetch()} busy={custQ.isFetching} />
        </div>
      ) : !rows.length ? (
        <div className="rounded-card bg-surface ring-1 ring-line">
          <Empty icon={<Users size={20} />} title={all.length ? 'Nothing matches' : 'No customers yet'} body={all.length ? 'Try another name or number.' : 'Every buyer who places an order shows up here with what they spent.'} />
        </div>
      ) : (
        <Table head={<tr><Th>Customer</Th><Th>Phone</Th><Th className="text-right">Orders</Th><Th className="text-right">Spent</Th><Th>Last order</Th><Th /></tr>}>
          {rows.map((c) => (
            <tr key={c.phone} className="transition-colors hover:bg-surface2">
              <Td>
                <div className="flex items-center gap-3">
                  <span className="flex h-7 w-7 items-center justify-center rounded-full bg-black/[.06] text-2xs font-semibold text-ink2">{(c.name || 'W').slice(0, 1).toUpperCase()}</span>
                  <span className="whitespace-nowrap font-medium">{c.name || 'Walk-in'}</span>
                  {c.orders > 1 && <span className="whitespace-nowrap rounded-full bg-okSoft px-1.5 py-0.5 text-2xs font-semibold text-ok">Repeat</span>}
                </div>
              </Td>
              <Td className="tnum whitespace-nowrap text-ink2">{phoneShow(c.phone) || '—'}</Td>
              <Td className="tnum text-right">{c.orders}</Td>
              <Td className="tnum text-right font-semibold">{inr(c.total_paise)}</Td>
              <Td className="whitespace-nowrap text-ink2">{when(c.last_order)}</Td>
              <Td className="text-right">
                {c.phone && <a href={`https://wa.me/${c.phone.replace(/\D/g, '')}`} target="_blank" rel="noreferrer"><Button size="sm" variant="secondary"><MessageCircle size={13} /> Chat</Button></a>}
              </Td>
            </tr>
          ))}
        </Table>
      )}
    </div>
  );
}
