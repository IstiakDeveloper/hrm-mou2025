import { useState } from 'react';
import { router } from '@inertiajs/react';
import { Button } from '@/components/ui/button';
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';

export interface MovementAttendanceEmployee {
  id: number;
  employee_code: string;
  name: string;
  name_bn?: string | null;
  pin?: string | null;
  branch_name?: string | null;
  designation: string | null;
  default_reason: string | null;
  override: boolean | null;
}

export default function MovementAutoAttendance({ employees }: { employees: MovementAttendanceEmployee[] }) {
  const [search, setSearch] = useState('');
  const [selectedId, setSelectedId] = useState('');
  const [mode, setMode] = useState('default');
  const [saving, setSaving] = useState(false);
  const [message, setMessage] = useState('');
  const employee = employees.find((item) => String(item.id) === selectedId);
  const currentMode = employee?.override == null ? 'default' : employee.override ? 'enabled' : 'disabled';
  const enabled = employee?.override ?? Boolean(employee?.default_reason);
  const matches = employees.filter((item) =>
    [item.name, item.name_bn, item.pin, item.employee_code].join(' ').toLowerCase().includes(search.trim().toLowerCase())
  );
  const selectClass = 'h-10 w-full rounded-md border border-input bg-background px-3 text-sm';

  return (
    <Card className="mb-6">
      <CardHeader>
        <CardTitle className="text-base">Movement Auto Attendance</CardTitle>
        <CardDescription>Official movements count toward attendance by default for Head Office staff, Regional Managers and Zonal Managers. Assign an exception for an individual employee.</CardDescription>
      </CardHeader>
      <CardContent>
        <form className="grid gap-4 md:grid-cols-2" onSubmit={(event) => {
          event.preventDefault();
          if (!employee || saving) return;
          setSaving(true);
          setMessage('');
          router.put(`/attendance/settings/movement-auto-attendance/${employee.id}`, { mode }, {
            preserveScroll: true,
            onSuccess: () => setMessage('Saved for future movements.'),
            onError: (errors) => setMessage(Object.values(errors).join(' ') || 'Could not save the assignment.'),
            onFinish: () => setSaving(false),
          });
        }}>
          <div className="space-y-2">
            <Label htmlFor="movement-attendance-search">Find employee</Label>
            <Input id="movement-attendance-search" value={search} disabled={saving} placeholder="Name, PIN or employee ID"
              onChange={(event) => { setSearch(event.target.value); setSelectedId(''); setMessage(''); }} />
          </div>
          <div className="space-y-2">
            <Label htmlFor="movement-attendance-employee">Employee</Label>
            <select id="movement-attendance-employee" className={selectClass} value={selectedId} disabled={saving}
              onChange={(event) => {
                setSelectedId(event.target.value);
                const item = matches.find((row) => String(row.id) === event.target.value);
                setMode(item?.override == null ? 'default' : item.override ? 'enabled' : 'disabled');
                setMessage('');
              }}>
              <option value="">{matches.length ? 'Select employee' : 'No matching employees'}</option>
              {matches.map((item) => <option key={item.id} value={item.id}>{item.name} · {item.pin || item.employee_code} · {item.branch_name}</option>)}
            </select>
          </div>
          {employee && <>
            <div className="space-y-1 text-sm">
              <p className="font-medium">{[employee.designation, employee.branch_name].filter(Boolean).join(' · ')}</p>
              <p>Currently {enabled ? 'enabled' : 'disabled'} · {currentMode === 'default' ? (employee.default_reason || 'Branch staff') + ' default' : 'Employee assignment'}</p>
            </div>
            <div className="space-y-2">
              <Label htmlFor="movement-attendance-mode">Rule for new movements</Label>
              <select id="movement-attendance-mode" className={selectClass} value={mode} disabled={saving} onChange={(e) => { setMode(e.target.value); setMessage(''); }}>
                <option value="default">Use default ({employee.default_reason ? 'enabled' : 'disabled'})</option>
                <option value="enabled">Enable for this employee</option>
                <option value="disabled">Disable for this employee</option>
              </select>
              <Button type="submit" size="sm" disabled={saving || mode === currentMode}>{saving ? 'Saving…' : 'Save assignment'}</Button>
            </div>
          </>}
          <p role="status" className="text-sm md:col-span-2 empty:hidden">{message}</p>
        </form>
      </CardContent>
    </Card>
  );
}
