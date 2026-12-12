import { assertEquals } from "jsr:@std/assert@1.0.19";
import { attendanceLabel } from "./load.ts";

Deno.test("attendance statuses are written in Portuguese, race as 'Prova'", () => {
  assertEquals(attendanceLabel("present"), "Presente");
  assertEquals(attendanceLabel("absent"), "Falta");
  assertEquals(attendanceLabel("excused"), "Justificada");
  assertEquals(attendanceLabel("race"), "Prova");
});
