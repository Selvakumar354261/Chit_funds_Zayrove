import { useEffect, useState } from "react";
import { api } from "../api/client";

export type FileKind = "id_doc" | "photo";

/** Files need the auth header, so fetch them as blobs instead of plain <img src>. */
export function useMemberFile(memberId: number, kind: FileKind, file: string | null) {
  const [url, setUrl] = useState<string | null>(null);
  useEffect(() => {
    if (!file) return setUrl(null);
    let objUrl: string | null = null;
    api
      .get<Blob>(`/members/${memberId}/files/${kind}`, { responseType: "blob" })
      .then((r) => {
        objUrl = URL.createObjectURL(r.data);
        setUrl(objUrl);
      })
      .catch(() => setUrl(null));
    return () => {
      if (objUrl) URL.revokeObjectURL(objUrl);
    };
  }, [memberId, kind, file]);
  return url;
}

export const uploadMemberFile = (memberId: number, kind: FileKind, f: File) =>
  api.put(`/members/${memberId}/files/${kind}`, f, { headers: { "Content-Type": f.type } });

export async function openMemberFile(memberId: number, kind: FileKind) {
  const win = window.open("", "_blank");
  const r = await api.get<Blob>(`/members/${memberId}/files/${kind}`, { responseType: "blob" });
  const url = URL.createObjectURL(r.data);
  if (win) win.location.href = url;
  else window.location.href = url;
}

export function MemberAvatar({
  memberId,
  name,
  photo,
  size = "md",
}: {
  memberId: number;
  name: string;
  photo: string | null;
  size?: "sm" | "md" | "lg" | "xl";
}) {
  const url = useMemberFile(memberId, "photo", photo);
  return (
    <span className={`avatar ${size}`}>
      {url ? <img src={url} alt={name} /> : name.charAt(0).toUpperCase()}
    </span>
  );
}
