from unittest import TestCase, main
from unittest.mock import Mock
from sync_tour import TourAPI, convert, locality, download, districts


class TourImportTests(TestCase):
    def setUp(self):
        self.row = dict(title="테스트점", addr1="경기도 수원시 예시로 1",
                        addr2="2층", contentid="100", contenttypeid="39",
                        mapx="127.0", mapy="37.3")

    def test_address_and_types(self):
        place = convert(self.row, set())
        self.assertEqual(place[1:4], ["수원", "테스트점", 1])
        self.assertEqual(place[4:6], [37.3, 127.0])
        self.assertEqual(place[-1], "경기도 수원시 예시로 1 2층")
        self.assertEqual(convert(dict(self.row, cat3="A05020900"), set())[3], 2)
        self.assertEqual(convert(dict(self.row, lclsSystm3="test"), {"test"})[3], 2)
        self.assertIsNone(convert(dict(self.row, addr1=""), set()))
        self.assertIsNone(convert(dict(self.row, mapx="0"), set()))
        self.assertNotEqual(locality("광주광역시 동구"), locality("경기도 광주시"))
        self.assertNotEqual(locality("강원특별자치도 고성군"), locality("경상남도 고성군"))

    def test_multiple_pages(self):
        api = TourAPI("unused")
        api.page = Mock(side_effect=[dict(items=dict(item=[self.row]), totalCount=2),
                                     dict(items=dict(item=dict(self.row, contentid="101")), totalCount=2)])
        self.assertEqual([p["contentid"] for p in api.rows("areaBasedList2")], ["100", "101"])

    def test_photos_keep_only_approved_paths_and_license(self):
        original = "resource/03/12303_image2_1.JPG"
        small = "resource/03/12303_image3_1.JPG"
        row = dict(self.row, cpyrhtDivCd="Type3",
                   firstimage="http://tong.visitkorea.or.kr/cms/"+original,
                   firstimage2="https://tong.visitkorea.or.kr/cms/"+small)
        self.assertEqual(convert(row, set())[7], [3, original, small])
        self.assertEqual(len(convert(dict(row, cpyrhtDivCd=""), set())), 7)
        self.assertEqual(convert(dict(row, firstimage2=""), set())[7], [3, original, original])
        bad = dict(row, firstimage=row["firstimage"]+"?token=test",
                   firstimage2="https://example.com/cms/"+small)
        self.assertEqual(len(convert(bad, set())), 7)

    def test_new_categories_and_county_codes(self):
        self.assertEqual(convert(dict(self.row, lclsSystm2="FD05"), set())[3], 2)
        self.assertIsNone(convert(dict(self.row, lclsSystm2="FD04"), set()))
        self.assertIsNone(convert(dict(self.row, lclsSystm3="SH040300"), set()))
        api = Mock()
        api.rows.return_value = [
            dict(lDongRegnCd=r, lDongSignguCd=str(i), lDongSignguNm=d)
            for i, (r, d) in enumerate([("12", "해남군"), ("43", "진천군"), ("12", "동구")])
        ]
        self.assertEqual(list(districts(api).values()), [
            ("전남", "해남군", "해남"), ("충북", "진천군", "진천"), ("광주", "동구", "광주")])

    def test_national_download(self):
        api = Mock()
        api.rows.side_effect = [
            [{"lclsSystm3Cd":"test", "lclsSystm3Nm":"카페"}],
            [self.row, dict(self.row, title="테스트 음료",contentid="101", lclsSystm3="test")],
            *[[dict(self.row, title=f"장소{i}",contentid=str(i), contenttypeid=str(i))] for i in (12,14,38)],
        ]
        self.assertEqual([p[3] for p in download(api)], [1,2,4,3,5])


if __name__ == "__main__":
    main()
